#!/bin/bash
set -euo pipefail
trap 'echo "❌ ERROR: Something went wrong. Check backup.log for details." >&2' ERR

# --- Colors ---
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No color

LOCK_FILE="/tmp/backup.lock"

# --- Load config ---
CONFIG_FILE="backup.config"
if [ -f "$CONFIG_FILE" ]; then
    source "$CONFIG_FILE"
else
    echo "⚠️  Config file not found, using default values"
    BACKUP_DESTINATION="$HOME/backups"
    DAILY_KEEP=7
    EXCLUDE_PATTERNS=""
fi
DESTINATION="${BACKUP_DESTINATION:-$HOME/backups}"
mkdir -p "$DESTINATION"

# --- Handle command options ---
COMMAND="$1"

# 🧩 HELP MENU
if [[ "$COMMAND" == "--help" || "$COMMAND" == "-h" ]]; then
    echo "Usage:"
    echo "  ./backup.sh <folder_to_backup>             → Create a backup"
    echo "  ./backup.sh --dry-run <folder>             → Test run (no changes)"
    echo "  ./backup.sh --list                         → List all backups"
    echo "  ./backup.sh --restore <backup_file> --to <path> → Restore from backup"
    echo "  ./backup.sh --space-check <folder>         → Check if enough space exists"
    exit 0
fi

# 🗃️ LIST BACKUPS
if [ "$COMMAND" == "--list" ]; then
    echo -e "${BLUE}📦 Available Backups:${NC}"
    ls -lh "$DESTINATION"/backup-*.tar.gz 2>/dev/null || echo "No backups found."
    exit 0
fi

# 🧾 RESTORE FUNCTION
if [ "$COMMAND" == "--restore" ]; then
    BACKUP_FILE="$2"
    if [ "$3" != "--to" ]; then
        echo "Usage: ./backup.sh --restore <backup.tar.gz> --to <destination_folder>"
        exit 1
    fi
    RESTORE_PATH="$4"

    if [ ! -f "$BACKUP_FILE" ]; then
        echo "❌ Backup file not found: $BACKUP_FILE"
        exit 1
    fi

    mkdir -p "$RESTORE_PATH"
    tar -xzf "$BACKUP_FILE" -C "$RESTORE_PATH"
    echo "✅ Backup restored to: $RESTORE_PATH"
    exit 0
fi

# 💾 SPACE CHECK FUNCTION
if [ "$COMMAND" == "--space-check" ]; then
    FOLDER="$2"
    REQUIRED_SPACE=$(du -s "$FOLDER" | awk '{print $1}')
    AVAILABLE_SPACE=$(df "$DESTINATION" | awk 'NR==2 {print $4}')

    echo "📊 Required: $REQUIRED_SPACE KB | Available: $AVAILABLE_SPACE KB"
    if (( AVAILABLE_SPACE > REQUIRED_SPACE * 2 )); then
        echo "✅ Enough space for backup."
    else
        echo "⚠️  Low space! Please free up disk space."
    fi
    exit 0
fi

# --- NORMAL BACKUP PROCESS ---
SOURCE_FOLDER="$COMMAND"
if [ -z "$SOURCE_FOLDER" ]; then
  echo "Usage: $0 <folder_to_backup>"
  exit 1
fi

if [ ! -d "$SOURCE_FOLDER" ]; then
  echo "Error: Source folder not found: $SOURCE_FOLDER"
  exit 1
fi

# --- Prevent multiple backups ---
if [ -f "$LOCK_FILE" ]; then
    echo "🚫 Backup already in progress (lock file found: $LOCK_FILE)"
    exit 1
fi
touch "$LOCK_FILE"
trap "rm -f '$LOCK_FILE'" EXIT

# --- Exclusions ---
EXCLUDE_ARGS=()
IFS=',' read -r -a patterns <<< "$EXCLUDE_PATTERNS"
for pattern in "${patterns[@]}"; do
    EXCLUDE_ARGS+=("--exclude=$pattern")
done

# --- Create backup ---
TIMESTAMP=$(date +"%Y-%m-%d-%H%M")
BACKUP_NAME="backup-$TIMESTAMP.tar.gz"
BACKUP_PATH="$DESTINATION/$BACKUP_NAME"

# Space check before backup
REQUIRED_SPACE=$(du -s "$SOURCE_FOLDER" | awk '{print $1}')
AVAILABLE_SPACE=$(df "$DESTINATION" | awk 'NR==2 {print $4}')
if (( AVAILABLE_SPACE < REQUIRED_SPACE * 2 )); then
    echo "❌ Not enough space to perform backup!"
    echo "Space check failed for $SOURCE_FOLDER" >> "$DESTINATION/email.txt"
    exit 1
fi

tar -czf "$BACKUP_PATH" "${EXCLUDE_ARGS[@]}" "$SOURCE_FOLDER"
echo -e "${GREEN}✅ Backup created:${NC} $BACKUP_PATH"

# --- Create checksum ---
CHECKSUM_FILE="$BACKUP_PATH.sha256"
sha256sum "$BACKUP_PATH" > "$CHECKSUM_FILE"
echo "🔒 Checksum created: $CHECKSUM_FILE"

# --- Log and notify ---
LOG_FILE="$DESTINATION/backup.log"
{
    echo "-------------------------------"
    echo "Date: $(date)"
    echo "Source: $SOURCE_FOLDER"
    echo "Backup: $BACKUP_PATH"
    echo "Checksum: $CHECKSUM_FILE"
    echo "Status: SUCCESS"
} >> "$LOG_FILE"

echo "📝 Log updated: $LOG_FILE"

# --- Simulated email notification ---
{
    echo "Subject: Backup Completed"
    echo "Backup created successfully on $(date)"
    echo "File: $BACKUP_PATH"
} > "$DESTINATION/email.txt"
echo "📧 Email notification written to: $DESTINATION/email.txt"

# --- Rotation (delete old backups) ---
echo "🧹 Checking for old backups..."
cd "$DESTINATION" || exit 1
ALL_BACKUPS=($(ls -1tr backup-*.tar.gz))
KEEP_TOTAL=${DAILY_KEEP:-7}
BACKUP_COUNT=${#ALL_BACKUPS[@]}

if (( BACKUP_COUNT > KEEP_TOTAL )); then
    DELETE_COUNT=$((BACKUP_COUNT - KEEP_TOTAL))
    echo "Deleting $DELETE_COUNT old backups..."
    for (( i=0; i<DELETE_COUNT; i++ )); do
        rm -f "${ALL_BACKUPS[$i]}" "${ALL_BACKUPS[$i]}.sha256"
        echo "🗑️  Removed: ${ALL_BACKUPS[$i]}"
    done
fi

echo -e "${GREEN}✅ Backup process complete!${NC}"

# --- Placeholder for Incremental Backups ---
# (future improvement)
# rsync -av --link-dest=previous_backup SOURCE DEST
