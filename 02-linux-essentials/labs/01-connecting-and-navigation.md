# Lab 01: Launching Your Linux VM & Basic Navigation (1.5 Hours)

In this lab, you will spin up your first cloud server on AWS and learn how to move around the Linux command line without a mouse or graphical desktop.

---

## Part 1: Launch an Ubuntu VM on AWS EC2

1. Log in to the **AWS Management Console** (using your IAM user from Module 00).
2. In the top search bar, search for **EC2** and click **Launch instance**.
3. Configure the following settings:
   - **Name:** `linux-essentials-lab`
   - **Application and OS Images (AMI):** Select **Ubuntu** → **Ubuntu Server 24.04 LTS** _(Free tier eligible)_
   - **Instance type:** `t2.micro` or `t3.micro` _(Free tier eligible)_
   - **Key pair (login):**
     1. Click **Create new key pair**.
     2. Name it `devops-bootcamp-key`, keep type as **RSA** and format as **.pem**.
     3. Click **Create key pair** — your browser will download `devops-bootcamp-key.pem`.
   - **Network settings (Firewall):**
     1. Check **Allow SSH traffic from** → change `Anywhere` to **My IP** (secures your server so only your laptop can log in).
     2. Check **Allow HTTP traffic from the internet** (we will need this in next lab when we host a web server).
4. Click **Launch instance**, then click **View all instances**.
5. Wait until **Instance state** shows **Running** and copy the **Public IPv4 address**.

---

## Part 2: Connect to Your Linux Server via SSH

Open your laptop's terminal (**PowerShell** on Windows, **Terminal** on macOS/Linux) and run the commands below.

### On macOS / Linux:

```bash
# Move the key to your ~/.ssh folder and lock down its permissions
mv ~/Downloads/devops-bootcamp-key.pem ~/.ssh/
chmod 400 ~/.ssh/devops-bootcamp-key.pem

# Connect to the Ubuntu server
ssh -i ~/.ssh/devops-bootcamp-key.pem ubuntu@<YOUR-EC2-PUBLIC-IP>
```

### On Windows (PowerShell):

```powershell
# Connect directly from your Downloads folder
ssh -i \$HOME\Downloads\devops-bootcamp-key.pem ubuntu@<YOUR-EC2-PUBLIC-IP>
```

- When prompted _"Are you sure you want to continue connecting?"_, type **`yes`** and press Enter.
- You should now see a prompt like `ubuntu@ip-172-31-xx-xx:~$`. **Congratulations—you are inside a cloud Linux server!**

---

## Part 3: Exploring the Linux Filesystem

Unlike Windows (`C:\`, `D:\`), Linux has a single unified directory tree starting at `/` (called **root**).

Run these commands one by one and observe the output:

```bash
# 1. Print Working Directory (Where am I right now?)
pwd

# 2. List files and folders (including hidden files starting with a dot)
ls
ls -la

# 3. Explore standard top-level Linux directories
ls /
# Key folders to know as a DevOps engineer:
# /etc  -> System and application configuration files
# /var/log -> System and application log files
# /home -> User home directories (/home/ubuntu)
# /tmp  -> Temporary files (cleared on reboot)
```

---

## Part 4: Creating, Moving, Copying & Deleting Files

```bash
# 1. Create a practice workspace directory
mkdir -p devops-practice/logs
cd devops-practice

# 2. Create empty files
touch app.conf server.log

# 3. Write text into a file using echo and redirection (> overwrites, >> appends)
echo "APP_ENV=production" > app.conf
echo "APP_PORT=8080" >> app.conf

# 4. View file contents
cat app.conf

# 5. Edit a file interactively with nano (Ctrl+O then Enter to save, Ctrl+X to exit)
nano app.conf

# 6. Copy, rename/move, and delete files
cp app.conf app.conf.bak
mv server.log logs/server.log
rm app.conf.bak
```

---

## Part 5: Searching Files & Logs (Essential DevOps Skill)

When an application crashes in production, DevOps engineers inspect logs using `grep`, `head`, `tail`, and `find`.

```bash
# 1. View the first 10 and last 10 lines of the system authentication log
sudo head -n 10 /var/log/auth.log
sudo tail -n 15 /var/log/auth.log

# 2. Search for specific keywords inside log files (case-insensitive)
sudo grep -i "accepted" /var/log/auth.log

# 3. Find all .conf files inside /etc
sudo find /etc -name "*.conf" 2>/dev/null | head -n 20
```

> 💡 **Pro Tip:** The pipe symbol `|` sends the output of one command directly as input into the next command!
