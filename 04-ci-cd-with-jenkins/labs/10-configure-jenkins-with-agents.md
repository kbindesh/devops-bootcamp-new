# Lab 10: Distributed Builds — Configure an EC2 Agent Node, Build & Deploy Maven App to Test Env (EC2)

In production environments, running builds directly on the **Jenkins Controller (Master)** consumes CPU/memory and poses security risks. This lab scales your architecture across **three Amazon EC2 instances**: the **Jenkins Controller**, a dedicated **Ubuntu 24.04 Build Agent Node** where Git and Maven execute, and your **Test EC2 Environment** where the compiled `.jar` artifact is deployed.

---

## Multi-Node Architecture & Lab Roadmap

```text
[GitHub Repo] --(Webhook)--> [EC2 #1: Jenkins Controller]
                                      |
                         (SSH Agent Connection)
                                      v
                        [EC2 #2: Jenkins Build Agent]  <-- Runs Git & Maven (JDK 21)
                                      |
                         (Publish Over SSH / SCP)
                                      v
                        [EC2 #3: Test Environment]     <-- Runs Compiled .jar (JRE 21)
```

| Phase                        | Component                                               | Lab Status                  | Reference                                     |
| :--------------------------- | :------------------------------------------------------ | :-------------------------- | :-------------------------------------------- |
| **1. Jenkins Controller**    | EC2 #1 (`jenkins-ci-server`) + Jenkins LTS              | _Completed in Lab 02_       | `02-jenkins-installation-and-setup.md`        |
| **2. Repo & Webhook**        | Private GitHub Repo, PAT & Webhook                      | _Completed in Labs 07 & 08_ | `07-jenkins-github-private-repo-pat-maven.md` |
| **3. Test EC2 & SSH Plugin** | EC2 #3 (`app-test-server`) + Publish Over SSH           | _Completed in Lab 09_       | `09-end-to-end-freestyle-maven-ec2-deploy.md` |
| **4. Build Agent EC2**       | Launch **EC2 #2 (`jenkins-agent-01`)** + JDK 21 + Maven | **NEW (Part 1)**            | Dedicated worker machine for builds           |
| **5. Register Agent Node**   | Add SSH Credential & Node in Jenkins Controller         | **NEW (Part 2)**            | Connects Controller to Agent via SSH          |
| **6. Route Build & Deploy**  | Restrict Job to Agent Label & Deploy to Test EC2        | **NEW (Parts 3–4)**         | Offloads Maven build & ships `.jar` to Test   |

---

## Prerequisites

- **EC2 #1 (`jenkins-ci-server`):** Running Jenkins LTS with GitHub PAT credentials, GitHub Webhook, and **Publish Over SSH** configured for `test-ec2-server` (_from Labs 02, 07, 08, and 09_).
- **EC2 #3 (`app-test-server`):** Running Ubuntu 24.04 with OpenJDK 21 JRE and `/home/ubuntu/app-deploy` directory (_from Lab 09_).
- **AWS Console Access:** Permissions to launch **EC2 #2 (`jenkins-agent-01`)** and configure Security Groups.

---

## Part 1: Provision & Prepare the Jenkins Agent EC2 Instance _(NEW)_

Launch a dedicated **Ubuntu 24.04** EC2 worker node and install the tools required for it to act as a Jenkins agent and compile Maven projects.

### 1. Launch the Agent EC2 Instance

1. In the **AWS Management Console**, navigate to **EC2** > **Launch instances**.
2. Configure the instance:
   - **Name:** `jenkins-agent-01`
   - **AMI:** `Ubuntu Server 24.04 LTS (HVM)`
   - **Instance type:** `t3.medium` (2 vCPUs, 4 GB RAM — recommended for smooth Maven builds)
   - **Key pair:** Select an existing `.pem` key pair (e.g., `jenkins-key-pair.pem`) or create `agent-node-key.pem`.
   - **Security Group Inbound Rules:**
     - **SSH (Port 22):** Allow from `0.0.0.0/0` (or specifically your Jenkins Controller's Public/Private IP)
3. Click **Launch instance** and note its **Public IPv4 Address** (`<AGENT_EC2_PUBLIC_IP>`).

### 2. Install JDK 21, Git, Maven & Create Agent Workspace

Connect to `jenkins-agent-01` via SSH and install **OpenJDK 21** (required for both the Jenkins `remoting.jar` agent process and compiling Java 21 code), **Git**, and **Apache Maven**:

```bash
ssh -i "agent-node-key.pem" ubuntu@<AGENT_EC2_PUBLIC_IP>

sudo apt update
sudo apt install -y fontconfig openjdk-21-jdk git maven

java -version
mvn -version
git --version
```

Create a dedicated remote root directory on the agent where Jenkins will store workspaces and agent binaries:

```bash
mkdir -p /home/ubuntu/jenkins-agent
```

---

## Part 2: Register the Agent Node on the Jenkins Controller _(NEW)_

### 1. Store the Agent's SSH Private Key in Jenkins

1. On your **Jenkins Controller Dashboard** (`http://<JENKINS_PUBLIC_IP>:8080`), navigate to **Manage Jenkins** > **Credentials**.
2. Click **System** > **Global credentials (unrestricted)** > **+ Add Credentials**.
3. Configure the SSH credential:
   - **Kind:** `SSH Username with private key`
   - **Scope:** `Global`
   - **ID:** `jenkins-agent-ssh-key`
   - **Description:** `SSH key for Ubuntu 24.04 EC2 Build Agent`
   - **Username:** `ubuntu`
   - **Private Key:** Select **Enter directly**, click **Add**, and paste the full contents of `agent-node-key.pem` (including `-----BEGIN ... KEY-----` and `-----END ... KEY-----`).
4. Click **Create**.

### 2. Add the Node in Jenkins

1. Navigate to **Manage Jenkins** > **Nodes**.
2. Click **+ New Node** in the top-right corner.
3. Enter **Node name:** `ubuntu24-maven-agent`, select **Permanent Agent**, and click **Create**.
4. Configure the node properties:
   - **Description:** `Ubuntu 24.04 EC2 Build Agent with JDK 21 and Maven`
   - **Number of executors:** `2`
   - **Remote root directory:** `/home/ubuntu/jenkins-agent`
   - **Labels:** `maven-jdk21-agent` _(used by jobs to target this node)_
   - **Usage:** Select **Only build jobs with label expressions matching this node** _(prevents unrelated jobs from accidentally running on this agent)_
   - **Launch method:** Select **Launch agents via SSH**
     - **Host:** `<AGENT_EC2_PUBLIC_IP>`
     - **Credentials:** Select `ubuntu (SSH key for Ubuntu 24.04 EC2 Build Agent)`
     - **Host Key Verification Strategy:** Select **Non verifying Verification Strategy** _(for lab environments)_
5. Click **Save**.

### 3. Verify Agent Connection

1. Click on **`ubuntu24-maven-agent`** in the Nodes list, then click **Log** in the left sidebar.
2. Confirm the agent connects and displays:
   ```text
   Agent successfully connected and online
   ```
   _(Tip: Optionally set **Number of executors** to `0` on the **Built-In Node** under **Manage Jenkins** > **Nodes** > **Built-In Node** > **Configure** to enforce best practice so no builds run on the Controller)._

---

## Part 3: Review Already-Completed Configuration _(Labs 07, 08 & 09)_

Before updating the job to use the new agent, confirm these components from previous labs remain active:

- **Source Code Management _(Lab 07)_:** Private GitHub repository (`private-maven-ci-demo.git`) with `github-pat-cred` attached.
- **Trigger _(Lab 08)_:** **GitHub hook trigger for GITScm polling** enabled.
- **Test EC2 Target _(Lab 09)_:** `test-ec2-server` configured under **Manage Jenkins** > **System** > **Publish over SSH** pointing to `<TEST_EC2_PUBLIC_IP>` (`/home/ubuntu/app-deploy`).

---

## Part 4: Configure the Job to Build on the Agent & Deploy to Test EC2 _(NEW)_

Update your existing Maven Freestyle job (`private-maven-github-build`)—or clone it into a new job named `distributed-maven-ec2-deploy`—so that building happens on **EC2 #2 (`ubuntu24-maven-agent`)** and deployment targets **EC2 #3 (`test-ec2-server`)**.

1. Open the job and click **Configure**.
2. **Restrict Execution to the Agent Node:**
   - Under **General**, check **Restrict where this project can be run**.
   - In **Label Expression**, enter:
     ```text
     maven-jdk21-agent
     ```
     _(Verify Jenkins displays a green note: `Label maven-jdk21-agent is serviced by 1 node`)._
3. **Verify Build Step (Runs on Agent):**
   - Under **Build Steps**, confirm **Invoke top-level Maven targets** is set to run `clean test package`.
   - _(Note: If using the system Maven installed via `apt` on the agent, ensure **Maven Version** is set to `(Default)` or matches `/usr/share/maven`)._
4. **Verify Post-Build Actions (Reports, Archiving & SSH Deployment):**
   - **Publish JUnit test result report:** `target/surefire-reports/*.xml` _(Jenkins automatically copies test reports from the Agent back to the Controller)_.
   - **Archive the artifacts:** `target/*.jar` _(Jenkins copies the `.jar` from the Agent workspace to the Controller's build archive)_.
   - **Send build artifacts over SSH:**
     - **Name:** `test-ec2-server`
     - **Source files:** `target/*.jar`
     - **Remove prefix:** `target`
     - **Exec command:**
       ```bash
       cd /home/ubuntu/app-deploy
       pkill -f 'private-maven-app-1.0.0.jar' || true
       java -jar private-maven-app-1.0.0.jar > app.log 2>&1
       cat app.log
       ```
5. Click **Save**.

---

## Part 5: Trigger & Verify the Distributed Build-and-Deploy Pipeline

1. **Trigger a Build:** Push a commit to `main` on GitHub (via Webhook from Lab 08) or click **Build Now**.
2. **Verify Execution on the Agent Node:**
   - Open **Console Output** for the running build.
   - Check the very first lines of the log to confirm it did **not** run on the Controller:
     ```text
     Running on ubuntu24-maven-agent in /home/ubuntu/jenkins-agent/workspace/private-maven-github-build
     ```
   - Watch Maven compile, test, and package the `.jar` inside `/home/ubuntu/jenkins-agent/workspace/...` on **EC2 #2**.
3. **Verify Deployment on the Test EC2 Server:**
   - At the end of **Console Output**, confirm `Publish Over SSH` connects to `test-ec2-server` (**EC2 #3**) and transfers `private-maven-app-1.0.0.jar`.
   - SSH into **EC2 #3 (`app-test-server`)** to verify the updated application output:
     ```bash
     cat /home/ubuntu/app-deploy/app.log
     ```

---

## Troubleshooting & AWS Cost Cleanup

- **Agent Fails to Launch via SSH:** Ensure **OpenJDK 21** is installed on the Agent (`java -version`)—Jenkins SSH agents require matching or compatible Java versions on both Controller and Agent. Also verify Port `22` is open on `jenkins-agent-01`.
