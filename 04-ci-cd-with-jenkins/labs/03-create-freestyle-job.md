# Lab 03: Creating Your First Jenkins Freestyle Job (UI-Driven)

This lab introduces core Jenkins building blocks using a **Freestyle Project**. You will configure **Credentials**, leverage **Plugins**, set up **Triggers**, define **Build Actions**, and automate **Post-Build Actions** directly from the web interface without writing application source code.

---

## Lab Architecture Overview

| Component             | Jenkins Feature Used                    | Purpose in This Lab                                                    |
| :-------------------- | :-------------------------------------- | :--------------------------------------------------------------------- |
| **Plugin**            | **Workspace Cleanup** & **Timestamper** | Adds timestamps to console logs and cleans the workspace before builds |
| **Credentials**       | **Secret Text**                         | Securely stores a simulated API key without exposing it in logs        |
| **Trigger**           | **Build Periodically (Cron)**           | Automatically runs the job every 5 minutes                             |
| **Build Action**      | **Execute Shell**                       | Runs basic system health checks and generates a dummy report artifact  |
| **Post-Build Action** | **Archive the Artifacts**               | Saves the generated report file in Jenkins build history               |

---

## Part 1: Verify Required Plugins

Before creating the job, confirm that two standard plugins (included in _Suggested Plugins_) are active:

1. From the Jenkins Dashboard, click **Manage Jenkins** > **Plugins**.
2. Click **Installed plugins** in the left menu.
3. Search for and verify both **Timestamper** and **Workspace Cleanup** are installed and enabled.

---

## Part 2: Create a Stored Credential

Store a sensitive value in Jenkins' encrypted credential store so jobs can use it safely without hardcoding secrets:

1. Navigate to **Manage Jenkins** > **Credentials**.
2. Under **Stores scoped to Jenkins**, click **System** > **Global credentials (unrestricted)**.
3. Click **+ Add Credentials** on the right.
4. Configure the credential fields:
   - **Kind:** `Secret text`
   - **Scope:** `Global`
   - **Secret:** `DEMO-API-KEY-98765`
   - **ID:** `demo-api-token`
   - **Description:** `Simulated API token for Lab 03`
5. Click **Create**.

---

## Part 3: Create the Freestyle Project

1. Return to the **Jenkins Dashboard** and click **+ New Item**.
2. Enter `system-health-check-job` as the item name.
3. Select **Freestyle project** and click **OK**.

---

## Part 4: Configure Triggers & Build Environment

Inside the job configuration page, scroll through the sections to configure automation and plugins:

### 1. Configure Build Triggers

1. Scroll to the **Triggers** section.
2. Check **Build periodically**.
3. In the **Schedule** box, enter the following cron expression to run the job every 5 minutes:

```text
H/5 * * * *
```

### 2. Configure Build Environment (Plugins & Credentials)

1. Scroll to the **Environment** section.
2. Check **Delete workspace before build starts** _(provided by the Workspace Cleanup plugin)_.
3. Check **Add timestamps to the Console Output** _(provided by the Timestamper plugin)_.
4. Check **Use secret text(s) or file(s)**.
5. Under **Bindings**, click **Add** > **Secret text**.
6. Set **Variable** to `MY_API_TOKEN` and select `demo-api-token` under **Credentials**.

---

## Part 5: Configure Build & Post-Build Actions

### 1. Add a Build Step

1. Scroll to the **Build Steps** section.
2. Click **Add build step** > **Execute shell**.
3. Paste the following commands to inspect server details, verify credential masking, and generate a report file:

```bash
echo "=== Starting System Health Check ==="
echo "Build Number: $BUILD_NUMBER"
echo "Host OS & Kernel: $(uname -a)"
echo "Using Secret Token: $MY_API_TOKEN"
uptime > health-report.txt
df -h >> health-report.txt
echo "=== Report Generated Successfully ==="
```

### 2. Add a Post-Build Action

1. Scroll to the **Post-build Actions** section.
2. Click **Add post-build action** > **Archive the artifacts**.
3. In **Files to archive**, enter:

```text
health-report.txt
```

4. Click **Save** at the bottom of the page.

---

## Part 6: Run and Verify the Job

1. On the project page, click **Build Now** in the left sidebar (or wait up to 5 minutes for the cron trigger to fire automatically).
2. Click on the build number (**#1**) under **Build History**.
3. Click **Console Output** to observe:
   - Timestamps alongside every log line.
   - Automatic masking of your secret (`Using Secret Token: ****`).
4. Return to the **Build #1** summary page and verify that **`health-report.txt`** is listed under **Build Artifacts**.

---

## Cleanup Reminder

Because the **Build periodically** trigger runs every 5 minutes, disable the job when you finish testing to save disk space:

- Open `system-health-check-job` and click **Disable Project**.
