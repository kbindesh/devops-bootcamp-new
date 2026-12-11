# Lab 01: Installing Docker Engine on Ubuntu 24.04 (Amazon EC2)

**Module:** `01-setup-and-basics`  
**Duration:** 25 Minutes  
**Goal:** Install the official Docker Engine (`docker-ce`), Buildx, and Docker Compose v2 plugin on an Amazon EC2 Ubuntu 24.04 LTS instance, configure non-root `docker` group access, and verify external port reachability.

> 💡 **Why avoid `sudo apt install docker.io`?** Ubuntu's default `docker.io` package is often outdated and lacks the modern `Docker Buildx` and `Compose v2` plugins. In production and throughout this bootcamp, always install directly from Docker's official APT repository.

---

## Step 1: Verify EC2 Security Group Inbound Rules

Before installing Docker, confirm in the **AWS Management Console (EC2 → Security Groups)** that your instance allows inbound traffic on the ports required for today's labs:

| Type       | Protocol | Port Range | Source      | Purpose                  |
| :--------- | :------- | :--------- | :---------- | :----------------------- |
| SSH        | TCP      | `22`       | Your IP     | Terminal access          |
| Custom TCP | TCP      | `8080`     | `0.0.0.0/0` | Web / Nginx containers   |
| Custom TCP | TCP      | `8081`     | `0.0.0.0/0` | Secondary web containers |
| Custom TCP | TCP      | `5000`     | `0.0.0.0/0` | Backend Python API labs  |

---

## Step 2: Connect to Your EC2 Host & Clean Up Old Packages

1. SSH into your Ubuntu 24.04 instance:

   ```bash
   ssh -i <your-key.pem> ubuntu@<EC2-PUBLIC-IP>
   ```

2. Verify you are running Ubuntu 24.04 LTS (`noble`):

   ```bash
   lsb_release -a
   ```

3. Remove any unofficial or conflicting container packages if they exist:
   ```bash
   for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
     sudo apt-get remove -y \$pkg
   done
   ```

---

## Step 3: Add Docker's Official APT Repository

1. Update package indexes and install `ca-certificates` and `curl`:

   ```bash
   sudo apt-get update
   sudo apt-get install -y ca-certificates curl
   ```

2. Create the keyring directory and download Docker's official GPG key:

   ```bash
   sudo install -m 0755 -d /etc/apt/keyrings
   sudo curl -fsSL https://docker.com -o /etc/apt/keyrings/docker.asc
   sudo chmod a+r /etc/apt/keyrings/docker.asc
   ```

3. Register Docker's stable APT repository for Ubuntu 24.04 (`noble`):

   ```bash
   echo \
     "deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://docker.com \
     \$(. /etc/os-release && echo "\({UBUNTU_CODENAME:-\)VERSION_CODENAME}") stable" | \
     sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

   sudo apt-get update
   ```

---

## Step 4: Install Docker Engine, Buildx, and Compose v2

1. Install the latest Docker packages:

   ```bash
   sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
   ```

2. Confirm that the Docker systemd service is **active (running)** and enabled on boot:
   ```bash
   sudo systemctl status docker --no-pager
   ```

---

## Step 5: Configure Non-Root Access (`docker` Group)

By default, the Docker daemon listens on a Unix socket (`/var/run/docker.sock`) owned by `root`. Running `docker ps` right now as `ubuntu` will return a `permission denied` error.

1. Add your `ubuntu` user to the `docker` group:

   ```bash
   sudo usermod -aG docker \$USER
   ```

2. Activate the new group membership in your current shell session:
   ```bash
   newgrp docker
   ```

> ⚠️ **Security Note:** Membership in the `docker` group grants root-equivalent privileges on the host. While standard on developer workstations and training VMs, in production you should also run container processes as non-root users inside the container (covered in **Module 06**).

---

## Step 6: Validate Your Installation

1. Verify Docker Engine and Docker Compose v2 work **without `sudo`**:

   ```bash
   docker --version
   docker compose version
   ```

2. Run your first test container (`hello-world`):

   ```bash
   docker run --rm hello-world
   ```

   You should see the message: **`Hello from Docker! This message shows that your installation appears to be working correctly.`**

3. Run the bootcamp pre-flight script from the `05-docker` directory to verify disk space, daemon permissions, and free ports:
   ```bash
   cd ~/devops-bootcamp/05-docker
   ./scripts/check-prereqs.sh
   ```

> 💡 **Automated Alternative:** In future EC2 setups, you can automate Steps 2–5 by running `./scripts/install-docker-ubuntu24.sh` directly.

---

## ✅ Lab Checkpoint & Next Steps

Before moving on, ensure:

- `docker run --rm hello-world` succeeds without `sudo`.
- `./scripts/check-prereqs.sh` reports **0 failures**.
