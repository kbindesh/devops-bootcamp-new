# Lab 09: End-to-End CI/CD Freestyle Job — Build & Deploy Maven App to a Test EC2 Instance

This capstone Freestyle lab connects everything built across previous modules into an automated **Continuous Integration & Continuous Deployment (CI/CD)** workflow. When code is pushed to **GitHub**, **Jenkins** (on EC2 Server 1) automatically compiles and tests the **Java 21 Maven** application, packages the `.jar` artifact, securely transfers it via **SSH** to a dedicated **Test EC2 Server** (EC2 Server 2), and starts the application.

---

## Lab Roadmap: Reused vs. New Steps

| Phase                     | Component                                       | Lab Status            | Reference                                     |
| :------------------------ | :---------------------------------------------- | :-------------------- | :-------------------------------------------- |
| **1. CI Server Setup**    | Ubuntu 24.04 EC2 + JDK 21 + Jenkins LTS         | _Completed in Lab 02_ | `02-jenkins-installation-and-setup.md`        |
| **2. Build Tools & Repo** | Git, Maven, PAT Credentials & Maven App         | _Completed in Lab 07_ | `07-jenkins-github-private-repo-pat-maven.md` |
| **3. Instant Trigger**    | GitHub Webhook (`push` event)                   | _Completed in Lab 08_ | `08-jenkins-github-webhook-freestyle-job.md`  |
| **4. Target Server**      | Provision **Test EC2 Instance** + JDK 21        | **NEW (Part 1)**      | Target runtime environment for the `.jar`     |
| **5. SSH Deployment**     | **Publish Over SSH** Plugin + Post-Build Deploy | **NEW (Parts 2–4)**   | Transfers artifact & restarts app remotely    |

---

## Prerequisites

- **EC2 Instance 1 (Jenkins CI Server):** Running Ubuntu 24.04, JDK 21, Maven, and Jenkins LTS (`http://<JENKINS_PUBLIC_IP>:8080`) with your GitHub PAT and Webhook configured (_from Labs 02, 07, and 08_).
- **AWS Account Permissions:** Ability to launch a second EC2 instance and configure Security Groups.

---

## Part 1: Provision & Prepare the Target "Test" EC2 Instance _(NEW)_

Launch a second lightweight Ubuntu 24.04 instance that acts as your **Test Environment**.

### 1. Launch the Test EC2 Instance

1. In the **AWS Management Console**, navigate to **EC2** > **Launch instances**.
2. Configure the instance:
   - **Name:** `app-test-server`
   - **AMI:** `Ubuntu Server 24.04 LTS (HVM)`
   - **Instance type:** `t3.micro` (or `t2.micro` — sufficient for running the compiled `.jar`)
   - **Key pair:** Select your existing `.pem` key pair (e.g., `jenkins-key-pair.pem`) or create a new one (`test-server-key.pem`).
   - **Security Group Inbound Rules:**
     - **SSH (Port 22):** Allow from `0.0.0.0/0` (or specifically your Jenkins EC2 Public/Private IP)
     - **Custom TCP (Port 8081):** Allow from `0.0.0.0/0` _(if testing a web/REST `.jar` app)_
3. Click **Launch instance** and note its **Public IPv4 Address** (`<TEST_EC2_PUBLIC_IP>`).

### 2. Install JDK 21 Runtime & Create Deployment Directory on Test EC2

Connect to the new **Test EC2** instance via SSH and install **OpenJDK 21** (headless JRE/JDK is all that is needed to run the `.jar`):

```bash
ssh -i "test-server-key.pem" ubuntu@<TEST_EC2_PUBLIC_IP>

sudo apt update
sudo apt install -y openjdk-21-jre-headless
java -version

mkdir -p /home/ubuntu/app-deploy
```

---

## Part 2: Install & Configure "Publish Over SSH" in Jenkins _(NEW)_

Allow Jenkins to securely copy files (`scp`) and execute remote startup commands (`ssh`) on the Test EC2 server.

### 1. Install the Plugin

1. On your **Jenkins Dashboard**, navigate to **Manage Jenkins** > **Plugins** > **Available plugins**.
2. Search for **`Publish Over SSH`**, check the box, and click **Install**.

### 2. Configure the SSH Target Server

1. Navigate to **Manage Jenkins** > **System** and scroll to the bottom section titled **Publish over SSH**.
2. Under **SSH Servers**, click **Add** and configure:
   - **Name:** `test-ec2-server`
   - **Hostname:** `<TEST_EC2_PUBLIC_IP>`
   - **Username:** `ubuntu`
   - **Remote Directory:** `/home/ubuntu/app-deploy`
3. Click **Advanced...** below the server fields:
   - Check **Use password authentication, or use a different key**.
   - Open your private key file (`test-server-key.pem`) locally, copy the entire contents (including `-----BEGIN RSA PRIVATE KEY-----` and `-----END RSA PRIVATE KEY-----`), and paste it into the **Key** box.
4. Click **Test Configuration** in the bottom-right corner of the section—verify it displays **`Success`**.
5. Click **Save**.

---

## Part 3: Review Existing CI Configuration _(Completed in Labs 07 & 08)_

Open your existing Maven Freestyle job (`private-maven-github-build`) > **Configure** and verify these already-completed sections remain intact:

- **General & JDK _(Lab 07)_:** `JDK-21` is selected.
- **Source Code Management _(Lab 07)_:** Private GitHub repository URL (`https://github.com<YOUR_USERNAME>/private-maven-ci-demo.git`), `github-pat-cred` selected, branch set to `*/main`.
- **Triggers _(Lab 08)_:** **GitHub hook trigger for GITScm polling** is checked.
- **Build Steps _(Lab 07)_:** **Invoke top-level Maven targets** (`Maven-System`) running `clean test package`.
- **Existing Post-Build Actions _(Lab 07)_:** **Publish JUnit test result report** (`target/surefire-reports/*.xml`) and **Archive the artifacts** (`target/*.jar`).

---

## Part 4: Add the Continuous Deployment (CD) Post-Build Action _(NEW)_

Extend the same Freestyle job to automatically ship the `.jar` to your Test EC2 instance whenever Maven builds and tests pass:

1. In `private-maven-github-build` > **Configure**, scroll down to **Post-build Actions**.
2. Click **Add post-build action** > **Send build artifacts over SSH**.
3. Configure the **SSH Server** transfer set:
   - **Name:** Select `test-ec2-server`
   - **Source files:**
     ```text
     target/*.jar
     ```
   - **Remove prefix:**
     ```text
     target
     ```
     _(Ensures the `.jar` lands directly inside `/home/ubuntu/app-deploy/` rather than creating a `target/` subfolder)._
   - **Remote directory:** _(Leave blank — defaults to `/home/ubuntu/app-deploy` configured in Part 2)_
   - **Exec command:** Paste the following script to stop any previously running version, run the new `.jar`, and log its output:

```bash
cd /home/ubuntu/app-deploy
echo "=== Stopping existing application instance (if running) ==="
pkill -f 'private-maven-app-1.0.0.jar' || true

echo "=== Executing newly deployed JDK 21 artifact ==="
java -jar private-maven-app-1.0.0.jar > app.log 2>&1
cat app.log
```

_(Note: If deploying a long-running web service like Spring Boot, start it in the background with `nohup java -jar private-maven-app-1.0.0.jar > app.log 2>&1 &`)._

4. Click **Save**.

---

## Part 5: Trigger & Verify End-to-End CI/CD Flow

Test the entire automated pipeline from a single Git commit to live execution on the Test EC2 server:

1. **Push a Change to GitHub:** Edit `App.java` in your GitHub repository (for example, update the message to `"Deployed via End-to-End Jenkins CI/CD!"`) and commit to `main`.
2. **Watch Automated CI/CD in Jenkins:**
   - GitHub's webhook immediately triggers a new build in Jenkins.
   - Jenkins clones the private repo, runs JUnit tests, packages `private-maven-app-1.0.0.jar`, and transfers it over SSH.
   - Open **Console Output** and confirm the final lines show:
     ```text
     SSH: Connecting from host [ip-...]
     SSH: Connecting with configuration [test-ec2-server] ...
     SSH: EXEC: completed after 200 ms
     SSH: Disconnecting configuration [test-ec2-server] ...
     SSH: Transferred 1 file(s)
     Finished: SUCCESS
     ```
3. **Verify on the Test EC2 Instance:** Run the following on `app-test-server` to verify the `.jar` file and execution log arrived:

```bash
ls -lh /home/ubuntu/app-deploy/
cat /home/ubuntu/app-deploy/app.log
```

---

## Troubleshooting & Cost Cleanup

- **`SSH: Transferred 0 file(s)`:** Ensure **Source files** is `target/*.jar` (relative to the Jenkins workspace) and that `mvn clean package` ran before the post-build SSH step.
- **SSH Connection Timeout:** Verify the **Test EC2** Security Group allows inbound **Port 22** from your **Jenkins EC2** instance's Public IP.
- **AWS Cost Reminder:** Remember to **Stop** or **Terminate** both EC2 instances (`jenkins-ci-server` and `app-test-server`) from the AWS Console once you finish the lab.
