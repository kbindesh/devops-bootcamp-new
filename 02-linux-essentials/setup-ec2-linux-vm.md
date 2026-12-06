# 🖥️ Launching Your Linux Lab Server on AWS EC2

1. Open **AWS Management Console → EC2 → Launch Instance**.
2. **Name:** `linux-essentials-lab`

3. **AMI:** Ubuntu Server 24.04 LTS (Free tier eligible)
4. **Instance type:** `t2.micro` or `t3.micro`
5. **Key pair:** Create new key pair (`devops-key.pem`) → download it.
6. **Network settings (Security Group):**
   - Allow **SSH (22)** from **My IP**
   - Allow **HTTP (80)** from **Anywhere (`0.0.0.0/0`)**
7. Click **Launch Instance**, copy the **Public IPv4 address**, and connect.

## Connect to remote Linux VM using Mobaxterm (SSH Client) from a Windows system

- Download [Mobaxterm (Installer edition)](https://mobaxterm.mobatek.net/download-home-edition.html)

- You need following information about the remote Linux machine to connect:
  1. Public/Private IP Address or DNS Name
  2. SSH Key

- Launch Mobaxterm &rarr; Session &rarr; SSH
  - Remote host: EC2 instance Public IP/DNS Name
  - Specify username: `ubuntu`
  - Port: 22
  - Under "Advanced SSH settings" tab &rarr; Enable "Use private key" &rarr; Upload the private key (.pem) from your system

## Connect to remote Linux VM using ssh (SSH Client) from a linux system

```bash
chmod 400 ~/Downloads/devops-key.pem
ssh -i ~/Downloads/devops-key.pem ubuntu@<EC2-PUBLIC-IP>
```

## Cleanup Resources

**Stop or Terminate** the instance once lab is complete.
