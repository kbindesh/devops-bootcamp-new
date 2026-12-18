# 🚀 Capstone Project: Production CI/CD Pipeline for a Containerized Python Flask App

**Module:** `04-ci-cd-with-jenkins / pipelines / 02-jenkins-cd-pipeline-for-docker-app`  
**Target Environment:** Ubuntu 24.04 LTS (AWS EC2)  
**Tech Stack:** Python 3.12 (Flask), Pytest, SonarQube Cloud (SonarCloud), Docker (Multi-stage), Jenkins Declarative Pipeline, SSH Deployment

---

## 📋 Project Overview

In this capstone project, you will build an end-to-end, production-grade Continuous Integration and Continuous Deployment (CI/CD) pipeline using **Jenkins**. You will automate the lifecycle of a containerized Python Flask microservice—from code checkout, static compilation, and unit testing, to static code analysis via **SonarQube Cloud**, building a hardened, minimal Docker image, pushing it to **Docker Hub**, and deploying it to a remote **Docker Host (EC2)** over SSH.

### 🏗️ Architecture Flow

```text
[Developer Push] ──▶ [GitHub Repo] ──▶ [Jenkins Server (Ubuntu 24.04)]
                                              │
                     ┌────────────────────────┼────────────────────────┐
                     ▼                        ▼                        ▼
            [1. Compile & Test]      [2. SonarCloud Scan]     [3. Docker Build & Push]
            (Pytest + Coverage)       (Quality Gate Check)     (Multi-Stage + Non-Root)
                                                                       │
                                                                       ▼
                                                            [4. Remote EC2 Host]
                                                            (SSH Deploy + Healthcheck)
```

---

## 📂 Project Repository Structure

Ensure your repository follows this exact layout to maintain separation of concerns and optimize Docker build contexts:

```text
02-jenkins-cd-pipeline-for-docker-app/
├── app/
│   ├── __init__.py
│   └── main.py                 # Flask application & health endpoints
├── tests/
│   ├── __init__.py
│   └── test_main.py            # Pytest unit test suite
├── .dockerignore               # Excludes tests, git, cache, and CI files from image
├── .gitignore                  # Excludes Python/IDE artifacts from Git
├── Dockerfile                  # Hardened, multi-stage production Dockerfile
├── Jenkinsfile                 # Declarative CI/CD pipeline definition
├── requirements.txt            # Pinned production dependencies
├── requirements-dev.txt        # Pinned testing/CI dependencies
├── sonar-project.properties    # SonarQube Cloud configuration
└── README.md                   # Project documentation
```

---

## 🛠️ Prerequisites & Infrastructure Setup

Before running the pipeline, provision two **Ubuntu 24.04 LTS** EC2 instances (`t3.small` or `t3.medium` recommended for Jenkins).

### 1. Jenkins Server Setup (EC2 Instance #1)

Install Java 17, Jenkins, Docker, and Python virtual environment tools:

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y fontconfig openjdk-17-jre python3-pip python3-venv docker.io

# Enable Docker and add users to docker group
sudo systemctl enable --now docker
sudo usermod -aG docker ubuntu
# (After installing Jenkins via official apt repository, run:)
sudo usermod -aG docker jenkins
sudo systemctl restart jenkins
```

### 2. Required Jenkins Plugins

Navigate to **Manage Jenkins -> Plugins -> Available plugins** and install:

- **Docker Pipeline**
- **SonarQube Scanner for Jenkins**
- **SSH Agent**
- **Pipeline: Stage View**

### 3. Target Docker Host Setup (EC2 Instance #2)

Ensure Docker is installed and running on the target deployment server, and allow inbound traffic on port `5000` in your AWS Security Group:

```bash
sudo apt update && sudo apt install -y docker.io
sudo systemctl enable --now docker
sudo usermod -aG docker ubuntu
```

### 4. Configure Jenkins Credentials & Tools

Navigate to **Manage Jenkins -> Credentials -> System -> Global credentials** and add:

1. **`dockerhub-creds`** _(Username with password)_: Your Docker Hub username and Access Token.
2. **`sonar-token`** _(Secret text)_: Your SonarQube Cloud project token.
3. **`prod-ec2-ssh-key`** _(SSH Username with private key)_: Username `ubuntu` and the `.pem` private key for EC2 Instance #2.

Navigate to **Manage Jenkins -> System -> SonarQube servers**:

- **Name:** `SonarCloud`
- **Server URL:** `https://sonarcloud.io`
- **Server authentication token:** Select `sonar-token`

---

## 📄 Application & Configuration Files

### 1. `app/__init__.py` & `tests/__init__.py`

Create empty `__init__.py` files in both `app/` and `tests/` directories so Python treats them as packages.

### 2. `app/main.py`

```python
import os
from flask import Flask, jsonify

app = Flask(__name__)


@app.route("/", methods=["GET"])
def index():
    return jsonify({
        "service": "flask-devops-capstone",
        "status": "running",
        "version": os.getenv("APP_VERSION", "1.0.0")
    }), 200


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "healthy"}), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
```

### 3. `tests/test_main.py`

```python
import pytest
from app.main import app


@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as client:
        yield client


def test_index_endpoint(client):
    response = client.get("/")
    assert response.status_code == 200
    data = response.get_json()
    assert data["service"] == "flask-devops-capstone"
    assert data["status"] == "running"


def test_health_endpoint(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "healthy"}
```

### 4. `requirements.txt` & `requirements-dev.txt`

**`requirements.txt`** (Strictly runtime dependencies):

```text
Flask==3.0.3
gunicorn==22.0.0
```

**`requirements-dev.txt`** (Testing & coverage tools—never installed in production image):

```text
-r requirements.txt
pytest==8.2.2
pytest-cov==5.0.0
```

### 5. `.gitignore`

```text
__pycache__/
*.py[cod]
*$py.class
venv/
.venv/
.pytest_cache/
.coverage
coverage.xml
test-results.xml
.scannerwork/
.env
```

### 6. `.dockerignore`

Prevents bloating the Docker build context and stops sensitive/unnecessary files from leaking into layers:

```text
.git
.gitignore
__pycache__
*.pyc
*.pyo
.pytest_cache
.coverage
coverage.xml
test-results.xml
.scannerwork
tests/
venv/
.venv/
Jenkinsfile
README.md
sonar-project.properties
```

### 7. `Dockerfile` (Multi-Stage, Slim, Non-Root)

```dockerfile
# ==========================================
# Stage 1: Builder (Compile wheels)
# ==========================================
FROM python:3.12-slim AS builder

WORKDIR /build

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN pip install --upgrade pip && \
    pip install --no-cache-dir --prefix=/install -r requirements.txt

# ==========================================
# Stage 2: Production Runtime
# ==========================================
FROM python:3.12-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Create a dedicated non-root user and group
RUN groupadd -r appgroup && useradd -r -g appgroup appuser

# Copy only compiled dependencies from builder stage
COPY --from=builder /install /usr/local

# Copy only the application source code
COPY app/ ./app/

# Transfer ownership and drop root privileges
RUN chown -R appuser:appgroup /app
USER appuser

EXPOSE 5000

# Container healthcheck using Python stdlib (no curl/wget bloat needed)
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:5000/health')" || exit 1

# Run via Gunicorn production WSGI server
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "app.main:app"]
```

### 8. `sonar-project.properties`

Update `sonar.organization` and `sonar.projectKey` to match your SonarCloud account:

```properties
sonar.projectKey=your-org_flask-devops-capstone
sonar.organization=your-org
sonar.sources=app
sonar.tests=tests
sonar.python.version=3.12
sonar.python.coverage.reportPaths=coverage.xml
```

### 9. `Jenkinsfile` (Declarative Pipeline)

Update `DOCKER_REPO` and `PROD_SERVER_IP` in the `environment` block before running:

```groovy
pipeline {
    agent any

    environment {
        DOCKER_REPO      = "yourdockerhubusername/flask-devops-capstone"
        IMAGE_TAG        = "${env.BUILD_NUMBER}"
        CONTAINER_NAME   = "flask-capstone-app"
        PROD_SERVER_IP   = "13.232.XX.XX" // Replace with Target EC2 Public/Private IP
        PROD_SERVER_USER = "ubuntu"
        APP_PORT         = "5000"
    }

    options {
        buildDiscarder(logRotator(numToKeepStr: '10'))
        disableConcurrentBuilds()
        timestamps()
    }

    stages {
        stage('1. Checkout Code') {
            steps {
                checkout scm
            }
        }

        stage('2. Compile & Unit Test') {
            steps {
                sh '''
                    python3 -m venv venv
                    . venv/bin/activate
                    pip install --upgrade pip
                    pip install -r requirements-dev.txt

                    # Syntax & Bytecode Compilation Check
                    python -m compileall -q app/ tests/

                    # Run Pytest with XML Coverage Report for SonarCloud
                    pytest --cov=app --cov-report=xml:coverage.xml --junitxml=test-results.xml
                '''
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'test-results.xml'
                }
            }
        }

        stage('3. SonarQube Cloud Analysis') {
            steps {
                script {
                    def scannerHome = tool 'SonarScanner'
                    withSonarQubeEnv('SonarCloud') {
                        sh "${scannerHome}/bin/sonar-scanner"
                    }
                }
            }
        }

        stage('4. Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('5. Build & Push Optimized Docker Image') {
            steps {
                script {
                    docker.withRegistry('https://docker.io', 'dockerhub-creds') {
                        def customImage = docker.build("${DOCKER_REPO}:${IMAGE_TAG}", "--build-arg APP_VERSION=${IMAGE_TAG} .")
                        customImage.push()
                        customImage.push("latest")
                    }
                }
            }
        }

        stage('6. Deploy to Production EC2 via SSH') {
            steps {
                sshagent(credentials: ['prod-ec2-ssh-key']) {
                    sh """
                        ssh -o StrictHostKeyChecking=no ${PROD_SERVER_USER}@${PROD_SERVER_IP} << 'EOF'
                            echo "Pulling image ${DOCKER_REPO}:${IMAGE_TAG}..."
                            docker pull ${DOCKER_REPO}:${IMAGE_TAG}

                            echo "Stopping and removing old container if running..."
                            docker stop ${CONTAINER_NAME} || true
                            docker rm ${CONTAINER_NAME} || true

                            echo "Starting new container..."
                            docker run -d \\
                                --name ${CONTAINER_NAME} \\
                                --restart unless-stopped \\
                                -p ${APP_PORT}:5000 \\
                                -e APP_VERSION=${IMAGE_TAG} \\
                                ${DOCKER_REPO}:${IMAGE_TAG}

                            echo "Cleaning up dangling images..."
                            docker image prune -f
                        EOF
                    """
                }
            }
        }

        stage('7. Post-Deployment Smoke Test') {
            steps {
                sh """
                    sleep 5
                    curl -f http://${PROD_SERVER_IP}:${APP_PORT}/health
                """
            }
        }
    }

    post {
        always {
            sh 'rm -rf venv .pytest_cache .coverage coverage.xml test-results.xml'
            cleanWs()
        }
        success {
            echo "Deployment succeeded! Live at http://${PROD_SERVER_IP}:${APP_PORT}"
        }
        failure {
            echo "Pipeline failed. Review stage logs above."
        }
    }
}
```

---

## ✅ Verification & Grading Rubric for Trainees

Once the pipeline completes, verify your work against these production criteria:

1. **Image Size Optimization:** Run `docker images` on the EC2 host. The final image should be **under 160 MB** (compared to ~1 GB+ for standard `python:3.12` images).
2. **Security Posture:** Run `docker exec flask-capstone-app whoami`. The output must be `appuser` (never `root`).
3. **Zero Bloat:** Run `docker exec flask-capstone-app ls -la /app`. Verify that `tests/`, `Jenkinsfile`, and `requirements-dev.txt` do **not** exist inside the container.
4. **Live Endpoint Validation:**
   ```bash
   curl -i http://<PROD_SERVER_IP>:5000/
   ```
   Expected response: HTTP `200 OK` returning JSON with `"version"` matching your Jenkins build number.
