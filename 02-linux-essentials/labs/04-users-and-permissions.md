# Lab 04: Users, Groups & File Permissions (1.5 Hours)

"Permission denied" is one of the most common errors in Jenkins pipelines, Docker builds, and SSH connections. Understanding Linux ownership and permissions will save you hours of troubleshooting.

---

## Part 1: Understanding Users & `sudo`

```bash
# Who am I logged in as?
whoami

# Check my User ID (UID) and Group memberships (GID)
id

# Run a command with Administrator (root) privileges using 'sudo'
sudo ls /root
```

### Creating a New Developer User

```bash
# 1. Create a new user named 'devuser' with a home directory
sudo useradd -m -s /bin/bash devuser

# 2. Set a password for devuser
sudo passwd devuser

# 3. Create a group called 'devops' and add 'devuser' to it
sudo groupadd devops
sudo usermod -aG devops devuser

# 4. Verify group membership
id devuser
```

---

## Part 2: Reading Linux File Permissions

Run `ls -la` inside your `~/devops-practice` folder:

```bash
cd ~/devops-practice
ls -l app.conf
```

You will see output like: `-rw-rw-r-- 1 ubuntu ubuntu 34 Dec 2 10:15 app.conf`

Break down the first 10 characters (`-rw-rw-r--`):

- **`-`** (1st char): File type (`-` = regular file, `d` = directory).
- **`rw-`** (chars 2–4): **Owner** (`ubuntu`) permissions → Read + Write.
- **`rw-`** (chars 5–7): **Group** (`ubuntu`) permissions → Read + Write.
- **`r--`** (chars 8–10): **Others** (everyone else) permissions → Read only.

### Numeric (Octal) Permission Values

- **Read (`r`) = 4**
- **Write (`w`) = 2**
- **Execute (`x`) = 1**

|   Octal   |  Symbolic   | Meaning                                     | Common DevOps Use Case                  |
| :-------: | :---------: | :------------------------------------------ | :-------------------------------------- |
| **`755`** | `rwxr-xr-x` | Owner: full; Group/Others: read & execute   | Executable Bash scripts & directories   |
| **`644`** | `rw-r--r--` | Owner: read/write; Group/Others: read-only  | Config files (`nginx.conf`, YAML, HTML) |
| **`600`** | `rw-------` | Owner: read/write; Everyone else: no access | Secrets, `.env` files, credentials      |
| **`400`** | `r--------` | Owner: read-only; Everyone else: no access  | AWS EC2 `.pem` SSH private keys         |

---

## Part 3: Changing Permissions (`chmod`) & Ownership (`chown`)

```bash
# 1. Create a test script
echo '#!/bin/bash' > deploy.sh
echo 'echo "Deploying application..."' >> deploy.sh

# 2. Try running it right now (this will fail with Permission denied!)
./deploy.sh

# 3. Add execute permission using chmod (755)
chmod 755 deploy.sh
ls -l deploy.sh

# 4. Run it again — now it works!
./deploy.sh

# 5. Lock down a secret file so only the owner can read it
echo "DB_PASSWORD=SuperSecretPassword123" > secrets.env
chmod 600 secrets.env
ls -l secrets.env

# 6. Change file ownership to devuser and group devops
sudo chown devuser:devops app.conf
ls -l app.conf
```
