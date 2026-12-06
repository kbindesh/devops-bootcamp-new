# Lab 04: Pull Requests, `.gitignore` & Undoing Mistakes (1 Hour)

In this final Git lab, you will learn how to prevent secrets from leaking into Git, recover from common Git mistakes, and practice the **Fork & Pull Request** workflow on Windows 11 that you will use to submit every assignment in this bootcamp.

---

## Part 1: Preventing Secrets & Junk Files with `.gitignore`

DevOps repositories must **never** contain `.env` files, AWS `.pem` keys, build folders (`target/`, `node_modules/`), or Windows OS temporary files (`Thumbs.db`). A `.gitignore` file tells Git to automatically ignore matching files.

In **Git Bash**:

```bash
cd ~/devops-labs/git-bootcamp-demo

# 1. Create a fake secret key and temporary log file
echo "AWS_SECRET_ACCESS_KEY=AKIAIOSFODNN7EXAMPLE" > .env
echo "debug log data" > debug.log

# 2. Create a .gitignore file
cat << 'EOF' > .gitignore
# Secrets & Keys
.env
*.pem
*.key

# Logs & Windows/macOS files
*.log
Thumbs.db
desktop.ini
.DS_Store
EOF

# 3. Check git status — .env and debug.log are completely ignored!
git status

# 4. Commit the .gitignore file
git add .gitignore
git commit -m "Add .gitignore to exclude secrets and log files"
git push origin main
```

---

## Part 2: Undoing Mistakes Safely (`restore` & `revert`)

Every DevOps engineer makes mistakes in Git. Memorize these three recovery commands:

### 1. Discard Unsaved Edits in Working Directory (`git restore`)

```bash
echo "ACCIDENTAL BROKEN CODE" >> app.py
git status

# Undo changes in app.py back to the last commit
git restore app.py
cat app.py
```

### 2. Unstage a File You Added by Mistake (`git restore --staged`)

```bash
touch accidental-file.txt
git add accidental-file.txt
git status

# Remove from Staging Area without deleting the file
git restore --staged accidental-file.txt
rm accidental-file.txt
```

### 3. Safely Undo a Pushed Commit (`git revert`)

Never rewrite history (`git reset --hard`) on a shared `main` branch. Instead, use `git revert` to create a **new commit** that cleanly reverses a bad commit:

```bash
# 1. Make a "bad" commit and push it
echo "BUGGY_FEATURE = True" >> app.py
git add app.py
git commit -m "Add buggy feature"
git push origin main

# 2. Revert the latest commit (HEAD) safely
git revert HEAD --no-edit
git push origin main

# Check history — both the original commit and the revert commit are preserved cleanly!
git log --oneline -n 4
```

---

## Part 3: Bootcamp Assignment Submission Workflow (Fork & Pull Request)

Practice the exact workflow you will use from your Windows 11 machine to submit labs for trainer review:

1. **Fork the Bootcamp Repository:**
   - Open the main bootcamp repository URL on GitHub and click **Fork** (top right) → **Create fork**.
2. **Clone Your Fork onto Your Windows 11 Laptop:**
   ```bash
   cd ~/devops-labs
   git clone git@github.com:<your-username>/devops-bootcamp.git
   cd devops-bootcamp
   ```
3. **Create a Module Branch:**
   ```bash
   git switch -c lab/02-git-and-github
   ```
4. **Add Your Proof of Work:**
   - Create a file `02-git-and-github/trainee-notes.md` containing the output of `git log --oneline` from your `git-bootcamp-demo` repo.
   - Commit and push your branch:
     ```bash
     git add .
     git commit -m "Complete Module 02 Git & GitHub labs"
     git push -u origin lab/02-git-and-github
     ```
5. **Open a Pull Request inside Your Fork:**
   - Go to **your forked repository** on GitHub.
   - Click **Compare & pull request**.
   - **CRITICAL:** Ensure the base repository is **`<your-username>/devops-bootcamp` (`main`)** and compare branch is **`lab/02-git-and-github`**.
   - Tag your trainer (`@<trainer-username>`) in the PR description and click **Create pull request**.
