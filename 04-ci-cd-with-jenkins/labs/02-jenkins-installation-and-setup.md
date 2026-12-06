# Lab 02: Jenkins Installation and Setup on AWS EC2 (Ubuntu 24.04 + JDK 21)

This lab guides you through provisioning an **Amazon EC2** Ubuntu 24.04 instance, installing **OpenJDK 21** and **Jenkins LTS**, configuring network security, and unlocking the web interface.

---

## Prerequisites

- An active **AWS Account** with permissions to launch EC2 instances and configure Security Groups.
- An **SSH Key Pair** (`.pem` or `.ppk`) and basic Linux/SSH proficiency.

---

## Part 1: Launch an Amazon EC2 Instance

1. In the **AWS Management Console**, navigate to **EC2** > **Launch instances**.
2. Set the Name to `jenkins-ci-server` and choose **Ubuntu Server 24.04 LTS (HVM)**.
3. Choose the **`t3.medium`** instance type (2 vCPUs, 4 GB RAM) to prevent out-of-memory issues during builds.
4. Select or create an **SSH Key Pair** (e.g., `jenkins-key-pair.pem`).
5. Configure a **Security Group** with inbound rules for **SSH (Port 22)** and **Custom TCP (Port 8080)**.
6. Set the root storage volume to **20 GB (`gp3`)** and click **Launch instance**.

---

## Part 2: Connect via SSH and Install OpenJDK 21

### 1. Connect to Your EC2 Instance

On your local machine, restrict permissions on your private key and connect to the instance using its public IP address:

```bash
chmod 400 jenkins-key-pair.pem
ssh -i "jenkins-key-pair.pem" ubuntu@<EC2_PUBLIC_IP>
```

### 2. Update System Packages

Refresh the APT package index and upgrade existing packages on the server:

```bash
sudo apt update && sudo apt upgrade -y
```

### 3. Install OpenJDK 21

Install OpenJDK 21 along with `fontconfig` (required for rendering Jenkins UI charts and graphs), then verify the Java version:

```bash
sudo apt install -y fontconfig openjdk-21-jdk
java -version
```

---

## Part 3: Install and Start Jenkins LTS

### 1. Add the Official Jenkins Repository

Create the keyrings directory, download the Jenkins GPG signing key, and register the stable repository in your APT sources list:

```bash
sudo mkdir -p /etc/apt/keyrings
sudo wget -O /etc/apt/keyrings/jenkins-keyring.asc https://jenkins.io
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://jenkins.io binary/" | sudo tee /etc/apt/sources.list.d/jenkins.list > /dev/null
```

### 2. Install Jenkins

Update the package list to recognize the new repository and install Jenkins:

```bash
sudo apt update
sudo apt install -y jenkins
```

### 3. Enable and Verify the Jenkins Service

Configure Jenkins to start automatically on boot, start the service immediately, and verify that it is active and running:

```bash
sudo systemctl enable --now jenkins
sudo systemctl status jenkins
```

---

## Part 4: Complete the Web Setup Wizard

### 1. Retrieve the Initial Admin Password

Print the auto-generated 32-character administrator password from the server:

```bash
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```

### 2. Unlock and Customize Jenkins

1. Open your browser and navigate to `http://<EC2_PUBLIC_IP>:8080`.
2. Paste the administrator password into the **Administrator password** field and click **Continue**.
3. Select **Install suggested plugins** and wait for the installation to complete.
4. Fill out the form to create your **First Admin User** and click **Save and Continue**.
5. Confirm the default Jenkins URL (`http://<EC2_PUBLIC_IP>:8080/`) and click **Save and Finish**, then **Start using Jenkins**.

---

## Troubleshooting & Verification

### View Service Logs

If the Jenkins service fails to start or crashes, inspect the systemd logs:

```bash
sudo journalctl -u jenkins -n 50 --no-pager
```

### Additional Reminders

- **Network Access:** Ensure **Port `8080`** is allowed in your EC2 Security Group's inbound rules if the browser times out.
- **Cost Management:** Stop or terminate your EC2 instance from the AWS Console when finished to avoid ongoing charges.
