<div align="center">
  <img src=".github/banner.png" alt="Jenkins Docker Agent CI/CD Lab Banner" width="100%" />
</div>

# Jenkins Docker Agent CI/CD Lab (Python Flask)

![Jenkins](https://img.shields.io/badge/Jenkins-Pipeline-D24939?logo=jenkins&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Ephemeral_Agents-2496ED?logo=docker&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-3.0.3-000000?logo=flask&logoColor=white)

A hands-on, **zero-edit DevOps lab** demonstrating how to build, test, containerize, and deploy a Python Flask application using **Jenkins Declarative Pipelines** with **ephemeral Docker containers as build agents**.

---

## Architecture Overview

Instead of installing Python, `pytest`, or build tools permanently on your Jenkins controller, each pipeline stage spins up a disposable container on demand, mounts the workspace inside it, executes its tasks, and destroys the container upon completion:

```text
[GitHub Push] 
      │
      ▼
[Jenkins Controller] ──► Mounts shared workspace across ephemeral stages
      │
      ├──► Stage 1: python:3.11-slim (Runs pytest unit tests) ──► Container Destroyed
      │
      └──► Stage 2: docker:27-cli (Builds image, pushes to Docker Hub, deploys container) ──► Container Destroyed
```

---

## Repository Structure

```text
jenkins-docker-agent-flask-cicd/
├── .github/
│   └── banner.png          # Repository banner & GitHub Social Preview (1280x640)
├── .dockerignore           # Excludes non-runtime files from Docker build context
├── .gitignore              # Ignores Python cache and local virtual environments
├── app.py                  # Python Flask application (/ and /health endpoints)
├── test_app.py             # Pytest unit test suite
├── requirements.txt        # Pinned Python dependencies
├── Dockerfile              # Production container image definition
├── Jenkinsfile             # Parameterized zero-edit CI/CD pipeline
└── README.md               # Lab documentation
```

---

## Prerequisites

Before running this lab, ensure your Jenkins host (Linux VM or local server) meets these requirements:

1. **Docker Engine** installed and running (`docker --version`).
2. **Jenkins** installed with the **Docker Pipeline** (`docker-workflow`) plugin enabled:
   * Go to **Manage Jenkins** > **Plugins** > **Available plugins** > search and install **Docker Pipeline**.
3. **Docker Socket Permissions** granted to the `jenkins` user:
   ```bash
   sudo usermod -aG docker jenkins
   sudo systemctl restart jenkins
   ```
4. A **Docker Hub** account (for pushing the built container image).

---

## Quick Start (Fork & Run)

This repository is pre-configured so trainees can **fork and run it without editing any code**. The `Jenkinsfile` automatically reads your Docker Hub username from Jenkins Credentials.

### Step 1: Fork This Repository
Click **Fork** at the top right of this GitHub page to create your own copy.

### Step 2: Add Docker Hub Credentials in Jenkins
1. Open the **Jenkins Dashboard**.
2. Navigate to **Manage Jenkins** > **Credentials** > **System** > **Global credentials (unrestricted)**.
3. Click **+ Add Credentials** and enter:
   * **Kind:** `Username with password`
   * **Username:** Your Docker Hub username
   * **Password:** Your Docker Hub Access Token (or password)
   * **ID:** `dockerhub-creds` *(must match exact ID)*
4. Click **Create**.

### Step 3: Create the Jenkins Pipeline Job
1. Click **New Item** on the Jenkins Dashboard.
2. Enter the name `flask-docker-agent-cd`, choose **Pipeline**, and click **OK**.
3. Scroll to the **Pipeline** section:
   * **Definition:** `Pipeline script from SCM`
   * **SCM:** `Git`
   * **Repository URL:** Paste your forked GitHub repository URL
   * **Branch Specifier:** `*/main`
   * **Script Path:** `Jenkinsfile`
4. Click **Save**, then click **Build Now**.

---

## Verification

Once the pipeline succeeds, verify that your Flask container is running on port `5000`:

```bash
curl http://localhost:5000
```

Expected JSON response:
```json
{
  "message": "Hello from Jenkins Docker Agent!",
  "status": "running"
}
```

Check the health endpoint:
```bash
curl http://localhost:5000/health
```

---

## Troubleshooting Cheat Sheet

| Issue / Error Message | Cause | Solution |
| :--- | :--- | :--- |
| `permission denied while trying to connect to the Docker daemon socket` | The `jenkins` user lacks permissions to access `/var/run/docker.sock`. | Run `sudo usermod -aG docker jenkins && sudo systemctl restart jenkins`. |
| `docker: not found` inside pipeline logs | Missing **Docker Pipeline** plugin in Jenkins. | Install the **Docker Pipeline** plugin via **Manage Jenkins** > **Plugins**. |
| Pip install permission error inside container | Jenkins defaults to the host UID/GID inside containers, lacking write access to `/usr/local`. | Keep `args '-u root:root'` inside the `agent { docker { ... } }` block. |
| `Bind for 0.0.0.0:5000 failed: port is already allocated` | Another trainee or container is already using port `5000` on a shared lab host. | Change `-p 5000:5000` in the `Jenkinsfile` to a unique host port (e.g., `-p 5001:5000`). |
