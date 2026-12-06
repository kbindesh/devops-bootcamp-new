# Lab 06: Networking (1.5 Hours)

DevOps engineers spend much of their time debugging network ports and automating repetitive tasks with Bash scripts.

---

## Part 1: Essential Linux Networking Commands

Run these commands on your EC2 server to inspect IP addresses, open ports, DNS resolution, and HTTP endpoints:

```bash
# 1. Check your server's private IP address and network interfaces
ip -br a

# 2. Check which ports are currently listening on your server
# (-t = TCP, -u = UDP, -l = Listening, -p = Process name, -n = Numeric ports)
sudo ss -tulpn
# Notice port 22 (sshd) and port 80 (nginx) are LISTENing!

# 3. Test HTTP responses and inspect headers using curl
curl -I http://localhost
curl http://localhost

# 4. Test DNS resolution for a domain
dig google.com +short

# 5. Test basic network reachability (send 4 packets)
ping -c 4 8.8.8.8
```
