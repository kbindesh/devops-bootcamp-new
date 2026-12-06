# Bash Scripting

## Part 1: Writing Your First DevOps Bash Script

Every Bash script starts with `#!/bin/bash` (called the **shebang**), which tells Linux which interpreter should execute the file.

Create a script that checks if `nginx` is running and automatically restarts it if it is down:

```bash
cd ~/devops-practice
nano auto-heal-nginx.sh
```

Paste the following code into `auto-heal-nginx.sh`:

```bash
#!/bin/bash

SERVICE="nginx"
TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")

if systemctl is-active --quiet "$SERVICE"; then
    echo "[$TIMESTAMP] OK: $SERVICE is running smoothly."
else
    echo "[$TIMESTAMP] ALERT: $SERVICE is down! Attempting restart..."
    sudo systemctl start "$SERVICE"
    echo "[$TIMESTAMP] FIXED: $SERVICE has been restarted."
fi
```

Save (`Ctrl+O`, `Enter`) and exit (`Ctrl+X`), then test it:

```bash
# Make the script executable
chmod +x auto-heal-nginx.sh

# Test 1: Run while Nginx is healthy
./auto-heal-nginx.sh

# Test 2: Simulate an outage by stopping Nginx, then run the script!
sudo systemctl stop nginx
./auto-heal-nginx.sh
```

---

## Part 2: Automating Scripts with `cron`

`cron` is Linux's built-in job scheduler. A cron schedule uses 5 time fields:

```text
* * * * *  /path/to/script.sh
│ │ │ │ │
│ │ │ │ └── Day of week (0-6, Sunday=0)
│ │ │ └──── Month (1-12)
│ │ └────── Day of month (1-31)
│ └──────── Hour (0-23)
└────────── Minute (0-59)
```

Schedule your self-healing script to run **every minute** and log output to a file:

```bash
# Open the user crontab editor (choose nano if asked)
crontab -e

# Add this line at the bottom of the file:
* * * * * /home/ubuntu/devops-practice/auto-heal-nginx.sh >> /home/ubuntu/devops-practice/heal.log 2>&1
```

Wait 60 seconds, then verify your cron job ran automatically:

```bash
cat ~/devops-practice/heal.log
```

> 🧹 **Cleanup Tip:** Run `crontab -e` and delete or comment out (`#`) the test line once verified, and remember to **Stop/Terminate your EC2 instance** at the end of the session!
