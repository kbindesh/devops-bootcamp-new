# Lab 04: Mastering Jenkins Build Triggers (Ubuntu 24.04 EC2 + JDK 21)

This lab explores how to automate job execution using **Jenkins Build Triggers** on your **Amazon EC2 (Ubuntu 24.04 + JDK 21)** instance. You will configure and test **Scheduled (Cron)**, **Remote API**, **Upstream/Downstream Chaining**, **SCM Polling**, and **GitHub Webhook** triggers using hands-on examples.

---

## Prerequisites

- A running **Jenkins LTS** instance on **Ubuntu 24.04 EC2 (JDK 21)** with **Port `8080`** open in your EC2 Security Group.
- **Git** installed on the EC2 server (`sudo apt install -y git`).
- A free **GitHub account** (required for Part 4: SCM Polling & Webhooks).

---

## Trigger Types Overview

| Trigger Type                   | How It Works                                               | Best Use Case                                      |
| :----------------------------- | :--------------------------------------------------------- | :------------------------------------------------- |
| **Build Periodically**         | Runs on a fixed cron schedule regardless of code changes   | Nightly backups, health checks, scheduled reports  |
| **Trigger Builds Remotely**    | Fires via an authenticated HTTP GET/POST request           | External scripts, chatops, or third-party tools    |
| **Build After Other Projects** | Chains jobs together based on upstream build status        | Multi-stage pipelines (Build -> Test -> Deploy)    |
| **Poll SCM**                   | Periodically queries Git for new commits                   | Private networks where GitHub cannot reach Jenkins |
| **GitHub Hook Trigger**        | GitHub pushes an instant HTTP payload to Jenkins on commit | Real-time Continuous Integration (CI)              |

---

## Part 1: Build Periodically (Cron Trigger)

Jenkins uses standard 5-field cron syntax (`MINUTE HOUR DOM MONTH DOW`) plus the `H` (Hash) symbol to distribute load evenly across time intervals.

### 1. Create the Scheduled Job

1. From the Jenkins Dashboard, click **+ New Item**, name it `trigger-cron-demo`, select **Freestyle project**, and click **OK**.
2. Under **Triggers**, check **Build periodically**.
3. Enter the following schedule to trigger every 2 minutes:

```text
H/2 * * * *
```

### 2. Add a Build Step & Save

1. Under **Build Steps**, select **Add build step** > **Execute shell** and add:

```bash
echo "Cron Trigger Fired at: $(date)"
java -version
```

2. Click **Save** and wait 2 minutes to verify the automatic build appears in **Build History**.

_(Tip: Disable this project after verifying so it doesn't clutter your dashboard)._

---

## Part 2: Trigger Builds Remotely (API Token Trigger)

Trigger a job externally using `curl` from your local machine or EC2 terminal.

### 1. Generate a Jenkins User API Token

1. Click your **Username** (top-right corner) > **Security**.
2. Under **API Token**, click **Add new Token**, name it `ec2-cli-token`, click **Generate**, and copy the token value.

### 2. Configure the Remote Trigger Job

1. Create a new **Freestyle project** named `trigger-remote-demo`.
2. Under **Triggers**, check **Trigger builds remotely (e.g., from scripts)**.
3. Set **Authentication Token** to:

```text
MY_SECRET_TRIGGER_123
```

4. Add an **Execute shell** build step:

```bash
echo "Remote API Trigger executed Build #$BUILD_NUMBER"
```

5. Click **Save**.

### 3. Test from Your Terminal

Run the following `curl` command (replace `<USER>`, `<API_TOKEN>`, and `<EC2_PUBLIC_IP>`):

```bash
curl -X POST "http://<USER>:<API_TOKEN>@<EC2_PUBLIC_IP>:8080/job/trigger-remote-demo/build?token=MY_SECRET_TRIGGER_123"
```

Check the Jenkins UI to confirm a new build was immediately queued and executed.

---

## Part 3: Upstream / Downstream Job Chaining

Configure a downstream job (`deploy-staging-demo`) to trigger automatically only when an upstream job (`trigger-remote-demo`) succeeds.

### 1. Create the Downstream Job

1. Create a new **Freestyle project** named `deploy-staging-demo`.
2. Under **Triggers**, check **Build after other projects are built**.
3. Configure the fields:
   - **Projects to watch:** `trigger-remote-demo`
   - Select **Trigger only if build is stable**
4. Add an **Execute shell** build step:

```bash
echo "Upstream build succeeded! Deploying artifact to Staging..."
```

5. Click **Save**.

### 2. Test the Chain

1. Open `trigger-remote-demo` and click **Build Now**.
2. Once `trigger-remote-demo` finishes with a green checkmark, verify that `deploy-staging-demo` starts automatically.

---

## Part 4: GitHub Integration (Poll SCM vs. Webhooks)

### 1. Prepare Git on Your EC2 Instance

Ensure `git` is installed on your Ubuntu 24.04 EC2 instance:

```bash
sudo apt update && sudo apt install -y git
git --version
```

### 2. Create a GitHub-Connected Job

1. Create a new **Freestyle project** named `trigger-github-demo`.
2. Under **Source Code Management**, select **Git** and enter any public repository URL you own (e.g., `https://github.com<YOUR_USERNAME>/jenkins-trigger-lab.git`).
3. Set **Branch Specifier** to `*/main`.

### 3. Option A: Poll SCM (Pull Model)

1. Under **Triggers**, check **Poll SCM**.
2. Enter the following schedule to check GitHub every 3 minutes for new commits:

```text
H/3 * * * *
```

3. Add an **Execute shell** step (`ls -la && git log -1`), click **Save**, push a commit to GitHub, and watch Jenkins detect the change within 3 minutes.

### 4. Option B: GitHub Webhook (Instant Push Model)

1. In `trigger-github-demo` > **Configure** > **Triggers**, uncheck **Poll SCM** and check **GitHub hook trigger for GITScm polling**, then click **Save**.
2. Open your repository on **GitHub** > **Settings** > **Webhooks** > **Add webhook**.
3. Configure the webhook:
   - **Payload URL:** `http://<EC2_PUBLIC_IP>:8080/github-webhook/` _(include the trailing slash)_
   - **Content type:** `application/json`
   - **Events:** Select **Just the push event**
4. Click **Add webhook** (a green checkmark confirms GitHub reached your EC2 instance on Port `8080`).
5. Edit `README.md` in your GitHub repository and commit the change—Jenkins will trigger the build within seconds.

---

## Troubleshooting & EC2 Verification

- **Webhook Delivery Fails:** Confirm **Port `8080`** is open to `0.0.0.0/0` in your AWS EC2 Security Group so GitHub's webhook servers can reach Jenkins.
- **Git Clone Fails:** Verify `git` is installed on Ubuntu 24.04 (`which git`).
- **Clean Up:** Disable `trigger-cron-demo` and `trigger-github-demo` after completing the lab to prevent unnecessary background builds.
