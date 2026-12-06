# Lab 08: Automating Builds with a GitHub Webhook (Freestyle Job)

This lab teaches you how to replace manual builds and scheduled polling with real-time Continuous Integration (CI) using a **GitHub Webhook** on your **Amazon EC2 (Ubuntu 24.04 + JDK 21)** instance. Every time code is pushed to your GitHub repository, GitHub will immediately send an HTTP `POST` payload to Jenkins to trigger your Maven Freestyle build.

---

## Prerequisites

- A running **Jenkins LTS** instance on **Ubuntu 24.04 EC2 (JDK 21)** accessible via `http://<EC2_PUBLIC_IP>:8080`.
- Completed **Lab 07** (a working Maven Freestyle job named `private-maven-github-build` connected to your GitHub repository with PAT credentials).
- **Port `8080`** open to inbound traffic (`0.0.0.0/0`) in your **AWS EC2 Security Group** so GitHub's webhook servers can reach Jenkins.

---

## Polling vs. Webhook Architecture

| Feature                  | Poll SCM (Pull Model)                             | GitHub Webhook (Push Model)                       |
| :----------------------- | :------------------------------------------------ | :------------------------------------------------ |
| **Initiator**            | Jenkins queries GitHub on a schedule              | GitHub pushes an event to Jenkins immediately     |
| **Build Latency**        | Delayed by the cron interval (e.g., 1–5 mins)     | Near-instant (triggers within 1–3 seconds)        |
| **Network Load**         | Wastes CPU/network checking when no changes exist | Zero idle traffic; runs only when commits occur   |
| **Firewall Requirement** | Outbound internet access from EC2 only            | Inbound access to Jenkins Port `8080` from GitHub |

---

## Part 1: Verify Jenkins GitHub Plugin & EC2 Firewall

### 1. Confirm the GitHub Plugin is Installed

1. From the Jenkins Dashboard, go to **Manage Jenkins** > **Plugins** > **Installed plugins**.
2. Search for **GitHub plugin** (`github`) and ensure it is installed and active _(included by default when selecting "Install suggested plugins")_.

### 2. Verify EC2 Security Group Inbound Rules

1. Open the **AWS Management Console** > **EC2** > **Instances** > select your Jenkins server.
2. Click the **Security** tab and open your active **Security Group**.
3. Confirm an inbound rule exists for:
   - **Type:** Custom TCP
   - **Port range:** `8080`
   - **Source:** `0.0.0.0/0`

---

## Part 2: Enable the Webhook Trigger in Your Freestyle Job

1. Open your existing Maven Freestyle job (`private-maven-github-build`) from the Jenkins Dashboard.
2. Click **Configure** in the left sidebar.
3. Scroll down to the **Triggers** section.
4. Check **GitHub hook trigger for GITScm polling** _(uncheck **Poll SCM** if it was previously enabled)_.
5. Click **Save** at the bottom of the page.

_(Note: Jenkins requires at least one manual build to have run previously so it knows the current Git commit SHA before processing webhook events)._

---

## Part 3: Configure the Webhook in GitHub

1. Open your repository (`private-maven-ci-demo`) on **GitHub**.
2. Click **Settings** (top repository navigation bar) > **Webhooks** (left sidebar).
3. Click **Add webhook**.
4. Configure the webhook fields carefully:
   - **Payload URL:**
     ```text
     http://<EC2_PUBLIC_IP>:8080/github-webhook/
     ```
     _(Important: You must include the trailing slash `/` after `github-webhook`)_.
   - **Content type:** Select `application/json`
   - **Secret:** _(Optional — leave blank for basic lab setup)_
   - **SSL verification:** Enable SSL verification _(only applies if using HTTPS; ignored for HTTP)_
   - **Which events would you like to trigger this webhook?** Select **Just the push event**
   - **Active:** Checked
5. Click **Add webhook**.

### Verify the Initial Ping Delivery

1. GitHub automatically sends a `ping` test payload immediately after saving.
2. Refresh the **Webhooks** page in GitHub—you should see a **green checkmark (`✓`)** next to your webhook URL.
   _(If you see a red warning icon, click the webhook URL > **Recent Deliveries** to inspect the HTTP status code)._

---

## Part 4: Test End-to-End Automated CI Build

Push a code change to your GitHub repository to watch Jenkins trigger automatically:

1. In your GitHub repository, navigate to `src/main/java/com/example/ci/App.java` (or `README.md`).
2. Click the **Edit (pencil)** icon, update the greeting string or add a comment, and click **Commit changes...** directly to the `main` branch.
3. Switch immediately to your **Jenkins Dashboard** (`http://<EC2_PUBLIC_IP>:8080`).
4. Within 2–5 seconds, observe a new build (**#2**) appear automatically in the **Build Queue / Build History** of `private-maven-github-build`.
5. Click **Build #2** > **Console Output** and verify the top line reads:

```text
Started by GitHub push by <YOUR_GITHUB_USERNAME>
```

6. Click **GitHub Hook Log** in the left menu of the job page to inspect the exact polling and commit detection log triggered by the webhook.

---

## Troubleshooting Common Webhook Issues

| Symptom                                                   | Root Cause                                                    | Solution                                                                                             |
| :-------------------------------------------------------- | :------------------------------------------------------------ | :--------------------------------------------------------------------------------------------------- |
| **GitHub Delivery shows `Timeout` (504/502)**             | AWS EC2 Security Group blocks incoming traffic on Port `8080` | Add an inbound rule for TCP Port `8080` from `0.0.0.0/0` in AWS EC2                                  |
| **GitHub Delivery returns `404 Not Found`**               | Missing trailing slash in the Payload URL                     | Ensure URL ends with `/github-webhook/` (not `/github-webhook`)                                      |
| **GitHub Delivery returns `200 OK`, but no build starts** | Job trigger is unchecked or repo URL mismatch                 | Verify **GitHub hook trigger for GITScm polling** is checked and the Git URL matches the GitHub repo |
| **Build triggers for wrong branch**                       | Branch Specifier is too broad (`*`)                           | Restrict **Branch Specifier** under Source Code Management to `*/main`                               |
