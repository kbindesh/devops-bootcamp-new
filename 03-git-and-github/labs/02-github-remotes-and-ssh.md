# Lab 02: Connecting Windows 11 to GitHub via SSH (1 Hour)

GitHub no longer accepts account passwords for `git push` over HTTPS. Instead, DevOps engineers use **SSH keys** (a cryptographic public/private key pair) so your laptop and CI/CD pipelines can authenticate securely without typing passwords.

---

## Part 1: Generate an SSH Key on Windows 11

1. Open **Git Bash** on your Windows 11 laptop and run `ssh-keygen` (press **Enter** three times to accept the default path `C:\Users\<You>\.ssh\id_ed25519` and empty passphrase):
   ```bash
   ssh-keygen -t ed25519 -C "your-github-email@example.com"
   ```
2. Copy your **Public Key** (`id_ed25519.pub`) directly to your Windows clipboard using `clip`:
   ```bash
   cat ~/.ssh/id_ed25519.pub | clip
   ```
   _(You can also run `cat ~/.ssh/id_ed25519.pub` to view it on screen.)_
   > ⚠️ **Security Rule:** Share **only** `id_ed25519.pub` (public key). **Never** share or copy `id_ed25519` (private key).

---

## Part 2: Add the Public Key to Your GitHub Account

1. Open [github.com](https://github.com) in your browser and log in.
2. Click your **Profile Picture** (top right) → **Settings**.
3. In the left sidebar, click **SSH and GPG keys**.
4. Click **New SSH key**:
   - **Title:** `Windows-11-Laptop`
   - **Key type:** `Authentication Key`
   - **Key:** Press `Ctrl + V` to paste your `ssh-ed25519 ...` string.
5. Click **Add SSH key**.

### Test Your Connection from Git Bash

```bash
ssh -T git@github.com
```

- Type **`yes`** when asked about host authenticity.
- You should see: **`Hi <your-username>! You've successfully authenticated, but GitHub does not provide shell access.`**

---

## Part 3: Push Your Local Repository to GitHub

1. On GitHub, click the **`+`** icon (top right) → **New repository**.
   - **Repository name:** `git-bootcamp-demo`
   - **Visibility:** Public
   - **IMPORTANT:** Do **NOT** check _"Add a README file"_ or _".gitignore"_ (we already have local commits).
   - Click **Create repository**.
2. Copy the **SSH URL** shown on the screen (`git@github.com:<your-username>/git-bootcamp-demo.git`).
3. Back in **Git Bash**, link your local repo to GitHub (`origin`) and push:

```bash
cd ~/devops-labs/git-bootcamp-demo

# 1. Add GitHub as the remote repository named 'origin'
git remote add origin git@github.com:<your-username>/git-bootcamp-demo.git

# 2. Verify remote URL
git remote -v

# 3. Push your local 'main' branch to GitHub (-u sets upstream tracking)
git push -u origin main
```

4. Refresh your GitHub repository page in your browser—your `app.py` and commit history are now live on GitHub!

---

## Part 4: Pulling & Cloning Changes (`git pull` & `git clone`)

```bash
# 1. On GitHub's website, click "Add a README" -> type "Hello from GitHub UI" -> Commit changes.

# 2. Back in Git Bash on Windows 11, download those remote changes into your local repo:
git pull origin main
ls -la
cat README.md

# 3. Practice cloning a repository into a fresh Windows folder
cd ~/devops-labs
git clone git@github.com:<your-username>/git-bootcamp-demo.git cloned-demo
ls -la cloned-demo
```
