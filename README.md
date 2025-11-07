#  Backup Automation Script (`backup.sh`)

##  Project Overview

### What does your script do?
This script automatically creates **compressed backups** of any folder you choose.  
It:
- Saves the backup as a `.tar.gz` file.  
- Creates a **checksum** file to verify data integrity.  
- Keeps only the latest few backups (auto deletes old ones).  
- Logs every action in a log file.  
- Prevents two backups from running at the same time.  
- Includes a **dry-run mode** to test without making real changes.

### Why is it useful?
It saves time and reduces human error.  
You don’t have to remember to copy files manually — this script safely backs up your data, ensures it’s not corrupted, and keeps your backup folder clean by removing old backups.

---

##  How to Use It

### Installation Steps
1. Create a project folder and add these files:
   ```
   backup-system/
   ├── backup.sh
   ├── backup.config
   └── README.md
   ```
2. Open your terminal and make the script executable:
   ```bash
   chmod +x backup.sh
   ```
3. (Optional) Edit `backup.config` to set where backups are stored and what files to ignore.

---

### Basic Usage Examples

**Create a normal backup:**
```bash
./backup.sh /path/to/folder
```

**Run in dry-run mode (no actual files created):**
```bash
./backup.sh --dry-run /path/to/folder
```

**View your backup log:**
```bash
cat ~/backups/backup.log
```

---

### Command Options Explained

| Option | Description |
|--------|--------------|
| `<folder_path>` | Folder you want to back up |
| `--dry-run` | Tests what will happen without actually creating a backup |

---

##  How It Works

###  Rotation Algorithm
The script lists all existing backups in the destination folder.  
If there are more backups than allowed (for example, more than 7),  
it deletes the oldest ones and keeps only the latest ones.

Example:
```
10 backups found → keeps 7 → deletes 3 oldest
```

---

###  How Checksums Are Created
After making each backup, the script runs:
```bash
sha256sum backup-2025-11-07-1458.tar.gz > backup-2025-11-07-1458.tar.gz.sha256
```
This file stores a hash (unique code) for the backup.  
If the file changes or gets corrupted, the checksum will not match.

---

###  Folder Structure Example
```
/home/user/backups/
├── backup-2025-11-05-0900.tar.gz
├── backup-2025-11-05-0900.tar.gz.sha256
├── backup-2025-11-06-0900.tar.gz
├── backup-2025-11-06-0900.tar.gz.sha256
└── backup.log
```

---

##  Design Decisions

### Why This Approach
- Bash scripting works on all Linux and macOS systems without extra tools.  
- `tar` and `sha256sum` are simple, reliable, and already available on most systems.  
- Lock file prevents multiple backups from running at once.

### Challenges Faced
- Handling Windows-style paths (`C:/...`) in Git Bash.
- Preventing crashes when variables were unset.  
- Managing cleanup of old backups safely.

### How They Were Solved
- Letting `tar` automatically fix Windows-style paths.  
- Used `set -euo pipefail` to stop on any errors.  
- Used variables from the config file (`DAILY_KEEP`, etc.) to control cleanup.

---

##  Testing

### How It Was Tested
1. Ran normal backups and confirmed `.tar.gz` and `.sha256` files were created.  
2. Used dry-run mode to test without making changes.  
3. Created multiple backups to test the delete rotation.  
4. Tried running two backups at once to check lock file.  
5. Removed config file to test default values.  
6. Corrupted a backup file and verified checksum failed.

### Example Output
```
 Backup created: /home/user/backups/backup-2025-11-07-1458.tar.gz
 Checksum file created: /home/user/backups/backup-2025-11-07-1458.tar.gz.sha256
 Log updated: /home/user/backups/backup.log
 Checking for old backups to delete...
Found 10 backups, keeping 7, deleting 3 old ones...
```

---

## 🅕 Known Limitations

- Only daily cleanup (no separate weekly/monthly backup rotation).  
- No automatic restore option yet.  
- Works best on Linux/macOS or Git Bash (not for Windows CMD).  
- Does not send email or notifications after backup.

---

###  Future Improvements
- Add an option to restore backups easily.  
- Add email/notification alerts.  
- Include true weekly/monthly rotation logic.  
- Add disk space check before backup starts.

---

 **In summary**,  
This is a reliable, easy-to-understand **automated backup system** that keeps your data safe, organized, and verified with checksums.
