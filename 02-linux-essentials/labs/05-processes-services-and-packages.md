# Lab 05: Packages, Services & Resource Monitoring (1.5 Hours)

In this lab, you will install a real web server (**Nginx**), manage it as a background service using `systemd`, inspect live logs, and monitor server health.

---

## Part 1: Installing Software with `apt`

Ubuntu uses the `apt` (Advanced Package Tool) package manager to install software cleanly.

```bash
# 1. Refresh the local list of available packages and versions
sudo apt update

# 2. Install the Nginx web server and htop monitoring tool
sudo apt install -y nginx htop
```

---

## Part 2: Managing Background Services with `systemd`

Services (also called **daemons**) run continuously in the background—such as web servers, Docker, Jenkins, and databases.

```bash
# 1. Check if Nginx is running
sudo systemctl status nginx

# 2. Test your live web server!
# Open your laptop browser and visit: http://<YOUR-EC2-PUBLIC-IP>
# You should see the "Welcome to nginx!" page.

# 3. Practice stopping, starting, and restarting a service
sudo systemctl stop nginx
sudo systemctl start nginx
sudo systemctl restart nginx

# 4. Ensure Nginx automatically starts if the EC2 server reboots
sudo systemctl enable nginx
```

### Customizing the Web Page & Reading Service Logs

```bash
# Replace the default Nginx landing page with your own message
echo "<h1>Deployed on AWS Ubuntu EC2 by \$(whoami)</h1>" | sudo tee /var/www/html/index.html

# Refresh your browser at http://<YOUR-EC2-PUBLIC-IP> to see your update!

# View system logs for the Nginx service using journalctl
sudo journalctl -u nginx -n 20 --no-pager
```

---

## Part 3: Monitoring CPU, Memory, Disk & Processes

When an application slows down or crashes, check these four system metrics first:

```bash
# 1. Check Disk Space usage (human-readable)
df -h

# 2. Check Memory (RAM) usage in Megabytes
free -m

# 3. Check CPU load and system uptime
uptime

# 4. View running processes (filter for nginx)
ps aux | grep nginx

# 5. Interactive real-time CPU/Memory monitor (press 'q' to quit)
htop
```
