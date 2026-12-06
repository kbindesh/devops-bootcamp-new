# Lab 01: Git Fundamentals & Local Workflow on Windows 11 (1 Hour)

Before using GitHub, you need to understand how **Git** works locally on your Windows 11 machine.

### Git vs. GitHub

- **Git:** A free, open-source **Version Control System (VCS)** installed on your laptop. It takes snapshots ("commits") of your files over time so you can see who changed what, when, and why—and roll back anytime.
- **GitHub:** A web-based Git repository hosting and collaboration platform (available as a cloud-hosted SaaS on **github.com** or self-hosted via **GitHub Enterprise Server** on private/IaaS infrastructure) where teams review code and trigger CI/CD pipelines.

### The Three Areas of Git

Every file in a Git project moves through three stages:

1. **Working Directory:** Your normal Windows project folder where you create and edit files.
2. **Staging Area (Index):** A "loading dock" (`git add`) where you pick exactly which changes belong in your next snapshot.
3. **Local Repository (`.git`):** The permanent history (`git commit`) of saved snapshots stored inside a hidden `.git` folder.

---

## Part 1: Install & Configure Git on Windows 11

1. Download **Git for Windows** from [https://git-scm.com/](https://git-scm.com/) (64-bit Git for Windows Setup).
2. Run the installer with default options:
   - When asked to choose the default editor, select **Use Visual Studio Code as Git's default editor**.
   - Keep **Git Bash** enabled during installation.
3. Press the **Windows Key**, search for **Git Bash**, and open it.
   > 💡 **Tip:** **Git Bash** runs natively on Windows 11 and gives you the exact same Unix-style commands (`ls`, `mkdir`, `cat`, `ssh-keygen`) you learned in the previous module!

Run these setup commands inside **Git Bash** on your Windows 11 system:

```bash
# 1. Verify Git is installed
git --version

# 2. Configure your identity (attached to every commit you make)
git config --global user.name "Your Full Name"
git config --global user.email "your-github-email@example.com"

# 3. Set 'main' as the default branch name and VS Code as your editor
git config --global init.defaultBranch main
git config --global core.editor "code --wait"

# 4. Handle Windows vs. Linux line endings cleanly (important for DevOps scripts!)
git config --global core.autocrlf input

# 5. Verify your configuration
git config --list
```

---

## Part 2: Initialize a Repository & Make Your First Commits

Inside **Git Bash** on Windows 11 (`~` maps to `C:\Users\<YourWindowsUsername>`):

```bash
# 1. Create a new project folder on your Windows 11 drive and enter it
mkdir -p ~/devops-labs/git-bootcamp-demo
cd ~/devops-labs/git-bootcamp-demo

# 2. Initialize an empty Git repository
git init
ls -la
# Notice the hidden '.git' directory! Never delete this folder unless you want to erase all Git history.

# 3. Check the status of your repository
git status

# 4. Create a sample Python application file
cat << 'EOF' > app.py
print("Welcome to DevOps Bootcamp v1.0")
EOF

# 5. Check status again (app.py appears in red as 'Untracked')
git status

# 6. Move app.py to the Staging Area
git add app.py
git status
# Now app.py appears in green under 'Changes to be committed'

# 7. Save a permanent snapshot (commit) with a clear message
git commit -m "Initial commit: add app.py v1.0"
```

---

## Part 3: Inspecting Changes (`git diff` & `git log`)

Now let's modify our file on Windows 11 (either in Git Bash or VS Code) and see how Git tracks line-by-line changes:

```bash
# 1. Update app.py with a second line
echo 'print("Environment: Production")' >> app.py

# 2. Compare your Working Directory against the last commit
git diff

# 3. Stage and commit the update
git add app.py
git commit -m "Add production environment output to app.py"

# 4. View your commit history
git log
git log --oneline --graph --decorate
```
