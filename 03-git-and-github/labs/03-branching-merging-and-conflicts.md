# Lab 03: Branching, Merging & Conflict Resolution (1 Hour)

In real engineering teams, nobody pushes unfinished code directly to `main`. Instead, engineers create isolated **feature branches**, build and test their changes, and merge them back once ready.

---

## Part 1: Creating & Switching Branches

Open **Git Bash** on Windows 11:

```bash
cd ~/devops-labs/git-bootcamp-demo

# 1. List all local branches (* indicates your active branch)
git branch

# 2. Create a new branch named 'feature/login' and switch to it immediately
git switch -c feature/login
# (Older equivalent command: git checkout -b feature/login)

# 3. Verify you are on 'feature/login'
git branch
```

### Make a Commit on the Feature Branch

```bash
cat << 'EOF' > login.py
def login(user):
    return f"User {user} authenticated!"
EOF

git add login.py
git commit -m "Add user login module"

# Push the feature branch to GitHub
git push -u origin feature/login
```

---

## Part 2: Merging a Feature Branch into `main`

```bash
# 1. Switch back to the 'main' branch
git switch main

# Notice login.py is NOT here yet—'main' is completely untouched!
ls -la

# 2. Merge 'feature/login' into 'main'
git merge feature/login

# 3. Verify login.py is now on 'main' and push to GitHub
ls -la
git push origin main

# 4. Delete the merged local branch (cleanup best practice)
git branch -d feature/login
```

---

## Part 3: Intentionally Creating & Resolving a Merge Conflict

A **merge conflict** happens when two branches edit the **exact same line** of the same file. Git pauses the merge and asks a human to decide which version to keep.

### Step 1: Create Conflicting Edits on Two Branches

```bash
cd ~/devops-labs/git-bootcamp-demo

# 1. Create a new branch 'feature/banner-v2' and modify line 1 of app.py
git switch -c feature/banner-v2
sed -i 's/v1.0/v2.0 - Feature Branch/' app.py
git add app.py
git commit -m "Update banner to v2.0 on feature branch"

# 2. Switch back to 'main' and edit the SAME line differently!
git switch main
sed -i 's/v1.0/v1.5 - Hotfix Main/' app.py
git add app.py
git commit -m "Hotfix banner to v1.5 on main"
```

### Step 2: Trigger & Inspect the Conflict

```bash
git merge feature/banner-v2
```

Git will output:
`CONFLICT (content): Merge conflict in app.py`
`Automatic merge failed; fix conflicts and then commit the result.`

Open the folder in **VS Code** right from Git Bash to see the visual merge conflict helper:

```bash
code .
```

Inside `app.py`, you will see conflict markers:

```python
<<<<<<< HEAD
print("Welcome to DevOps Bootcamp v1.5 - Hotfix Main")
=======
print("Welcome to DevOps Bootcamp v2.0 - Feature Branch")
>>>>>>> feature/banner-v2
```

- `<<<<<<< HEAD` shows what is currently on your `main` branch.
- `>>>>>>> feature/banner-v2` shows what is coming from `feature/banner-v2`.

### Step 3: Resolve the Conflict & Complete the Merge

1. In **VS Code**, click **Accept Incoming Change** (or manually edit the file so both markers `<<<<<<<`, `=======`, `>>>>>>>` are removed and only the final code remains), then press **`Ctrl + S`** to save:
   ```python
   print("Welcome to DevOps Bootcamp v2.0 - Production")
   print("Environment: Production")
   ```
2. Back in **Git Bash**, stage the resolved file and commit the merge:

   ```bash
   git add app.py
   git commit -m "Resolve merge conflict in app.py banner"

   # View the commit graph and push to GitHub
   git log --oneline --graph --all
   git push origin main
   ```
