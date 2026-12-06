# Lab 02: File & Directory Management | Terminal Editors (`nano` & `vi`) (1 Hour)

On remote cloud servers, there is no Notepad or VS Code GUI. As a DevOps engineer, you will routinely organize project directories, archive logs, create symbolic links, and edit YAML/configuration files directly in the terminal using **`nano`** and **`vi`/`vim`**.

---

## Part 1: Advanced File & Directory Operations

Connect to your Ubuntu EC2 instance via SSH and run the following commands:

```bash
# 1. Create a nested project directory structure in one command (-p creates parent folders)
mkdir -p ~/devops-project/{app,config,logs,backups}

# 2. Verify the folder structure
ls -R ~/devops-project

# 3. Create sample files inside the folders
touch ~/devops-project/app/server.py
touch ~/devops-project/config/database.yml
touch ~/devops-project/logs/access.log

# 4. Copy files and entire directories (-r = recursive)
cp ~/devops-project/config/database.yml ~/devops-project/backups/database.yml.bak
cp -r ~/devops-project/config ~/devops-project/backups/config-backup

# 5. Move and rename files
mv ~/devops-project/logs/access.log ~/devops-project/logs/app-access.log

# 6. Create a Symbolic Link (Shortcut) — heavily used by Nginx & systemd!
ln -s ~/devops-project/config/database.yml ~/devops-project/db-link.yml
ls -l ~/devops-project/db-link.yml
```

### Archiving & Compressing Files (`tar`)

DevOps engineers use `tar` daily to package build artifacts and compress old log directories:

```bash
# Create a compressed .tar.gz archive of the config folder
# (-c = create, -z = gzip compress, -v = verbose, -f = filename)
tar -czvf ~/devops-project/backups/config-archive.tar.gz -C ~/devops-project config

# List contents of the archive without extracting
tar -tzvf ~/devops-project/backups/config-archive.tar.gz

# Extract the archive into /tmp to test it
tar -xzvf ~/devops-project/backups/config-archive.tar.gz -C /tmp
```

---

## Part 2: Editing Files with `nano` (Beginner-Friendly Editor)

`nano` is intuitive and displays its keyboard shortcuts (`^` means `Ctrl`) at the bottom of the screen.

```bash
nano ~/devops-project/config/app.env
```

1. Type the following configuration lines:
   ```text
   APP_NAME=payment-service
   APP_ENV=staging
   PORT=8080
   ```
2. Practice essential `nano` shortcuts:
   - **Search text:** Press `Ctrl + W`, type `PORT`, and press `Enter`.
   - **Cut a line:** Place cursor on a line and press `Ctrl + K`.
   - **Paste a line:** Press `Ctrl + U`.
   - **Save file:** Press `Ctrl + O`, then press `Enter` to confirm filename.
   - **Exit editor:** Press `Ctrl + X`.

---

## Part 3: Mastering `vi` / `vim` (Industry Standard Server Editor)

Every Linux container, minimal EC2 AMI, and rescue shell comes with `vi` pre-installed—even when `nano` is missing. Knowing `vi` is non-negotiable for DevOps engineers.

### Understanding `vi` Modes

Unlike normal editors, `vi` has **three distinct modes**:

1. **Normal Mode (Default):** Used for navigation, copying, deleting, and running commands. Press **`Esc`** at any time to return here.
2. **Insert Mode:** Used for typing text. Press **`i`** (insert before cursor) or **`a`** (append after cursor) from Normal Mode.
3. **Command-Line Mode:** Used to save, quit, or search/replace. Type **`:`** from Normal Mode.

### Hands-On `vi` Practice

```bash
vi ~/devops-project/config/database.yml
```

Follow these steps carefully inside `vi`:

1. **Enter Insert Mode:** Press **`i`** (you will see `-- INSERT --` at the bottom left).
2. Type the following YAML snippet:
   ```yaml
   database:
     host: db.internal.local
     port: 5432
     username: admin
     password: changeme
   ```
3. **Return to Normal Mode:** Press **`Esc`**.
4. **Practice Normal Mode Navigation & Editing (do NOT press `i`):**
   - Move cursor: Use arrow keys or **`h`** (left), **`j`** (down), **`k`** (up), **`l`** (right).
   - Jump to top of file: Press **`gg`**.
   - Jump to bottom of file: Press **`G`**.
   - Copy (yank) current line: Press **`yy`**.
   - Paste line below cursor: Press **`p`**.
   - Delete current line: Press **`dd`**.
   - Undo last change: Press **`u`**.
5. **Search & Replace in Command-Line Mode (from Normal Mode):**
   - Search for `5432`: Type **`/5432`** and press `Enter`.
   - Replace `changeme` with `prod_secret_99`: Type **`:%s/changeme/prod_secret_99/g`** and press `Enter`.
6. **Save and Quit:**
   - Save and exit: Type **`:wq`** and press `Enter`.
   - _(Tip: To quit WITHOUT saving changes if you make a mistake, press `Esc` and type **`:q!`**)_

Verify your saved file:

```bash
cat ~/devops-project/config/database.yml
```
