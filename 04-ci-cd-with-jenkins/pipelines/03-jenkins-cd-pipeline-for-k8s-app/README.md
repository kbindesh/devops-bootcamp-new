# Lab 15: Cloud-Native Jenkins CI/CD Pipeline — Docker-Only Agent, Python Flask, SonarQube, Docker Hub & Amazon EKS

This lab demonstrates a modern, zero-maintenance **Containerized CI/CD Pipeline** on **Ubuntu 24.04 EC2**. Instead of installing Python, `venv`, SonarScanner, AWS CLI, and `kubectl` directly on your EC2 server, your Jenkins Agent only needs **Docker**. Every stage dynamically spins up an official, disposable container (`python:3.12-slim`, `sonarsource/sonar-scanner-cli`, `amazon/aws-cli`, and `bitnami/kubectl`) on top of the shared workspace.

---

## Containerized Agent Architecture

```text
[GitHub Repo] --(Webhook)--> [EC2 #1: Jenkins Controller]
                                      |
                         (SSH Agent Connection)
                                      v
                        [EC2 #2: Docker-Only Agent] (Has ONLY JDK 21, Git & Docker)
                          |
                          +--> Container 1: python:3.12-slim (Lint + Pytest + Coverage)
                          +--> Container 2: sonarsource/sonar-scanner-cli (SonarCloud Scan)
                          +--> Host Docker: Build & Push Image to Docker Hub
                          +--> Container 3: amazon/aws-cli + kubectl (Deploy to Amazon EKS)
```

---

## Prerequisites

- **EC2 #1 (Jenkins Controller):** Running Ubuntu 24.04 + JDK 21 + Jenkins LTS _(from Lab 02)_.
- **EC2 #2 (Jenkins Agent Node):** Ubuntu 24.04 EC2 (`t3.medium`) registered in Jenkins with label `docker-agent` _(from Lab 10)_.
- **Amazon EKS Cluster:** An active EKS cluster (e.g., `demo-eks-cluster` in `ap-south-1`) with at least one worker node group online.
- **Accounts & Tokens:**
  - **GitHub Account** (with PAT credential `github-pat-cred` in Jenkins).
  - **SonarQube Cloud Account** (with Organization Key, `SonarCloud` configured in Jenkins System settings, and SonarQube Webhook `http://<JENKINS_PUBLIC_IP>:8080/sonarqube-webhook/` from Lab 12).
  - **Docker Hub Account** (with a Docker Hub Access Token).
  - **AWS IAM Credentials** with permissions to deploy to your Amazon EKS cluster.

---

## Part 1: Prepare the Minimal "Docker-Only" Jenkins Agent & Plugins

### 1. Install Only OpenJDK 21, Git & Docker on the Agent EC2 Node

SSH into your **Ubuntu 24.04 Jenkins Agent (`jenkins-agent-01`)** (or Controller if running single-node) and install **only** the three baseline tools:

```bash
sudo apt update
sudo apt install -y fontconfig openjdk-21-jdk git docker.io

# Allow the 'ubuntu' (agent SSH user) and 'jenkins' users to run Docker without sudo
sudo usermod -aG docker ubuntu
sudo usermod -aG docker jenkins || true
sudo systemctl enable --now docker
```

_(Note: After running `usermod`, reconnect your SSH session or reconnect the agent in **Manage Jenkins > Nodes** so the new `docker` group membership takes effect)._

### 2. Install the `Docker Pipeline` Plugin in Jenkins

1. On your **Jenkins Dashboard**, navigate to **Manage Jenkins** > **Plugins** > **Available plugins**.
2. Search for and install:
   - **`Docker Pipeline`** (`docker-workflow`) — enables `agent { docker { ... } }` inside `Jenkinsfile`.
   - **`SonarQube Scanner`** — enables `withSonarQubeEnv` and `waitForQualityGate` _(already installed in Lab 12)_.

---

## Part 2: Prepare the Python Flask App, Tests, Dockerfile & K8s Manifests

Create a new GitHub repository named **`flask-eks-ci-demo`** and add the following five files:

### 1. `requirements.txt`

```text
flask==3.1.0
gunicorn==23.0.0
pytest==8.3.4
pytest-cov==6.0.0
```

### 2. `app.py`

```python
import os
from flask import Flask, jsonify

app = Flask(__name__)

@app.route("/")
def home():
    return jsonify({
        "status": "healthy",
        "service": "python-flask-eks-demo",
        "version": os.getenv("APP_VERSION", "1.0.0")
    })

@app.route("/add/<int:a>/<int:b>")
def add(a, b):
    return jsonify({"a": a, "b": b, "result": a + b})

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
```

### 3. `test_app.py`

```python
import pytest
from app import app

@pytest.fixture
def client():
    app.config["TESTING"] = True
    with app.test_client() as client:
        yield client

def test_home_endpoint(client):
    response = client.get("/")
    assert response.status_code == 200
    data = response.get_json()
    assert data["status"] == "healthy"
    assert data["service"] == "python-flask-eks-demo"

def test_add_endpoint(client):
    response = client.get("/add/10/25")
    assert response.status_code == 200
    assert response.get_json()["result"] == 35
```

### 4. `Dockerfile`

```dockerfile
FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .

EXPOSE 5000

CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "app:app"]
```

### 5. `k8s/deployment.yaml`

Create a `k8s/` folder and add the Kubernetes **Deployment** and **LoadBalancer Service** manifest (update `<YOUR_DOCKERHUB_USERNAME>`):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: flask-demo-deployment
  labels:
    app: flask-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: flask-demo
  template:
    metadata:
      labels:
        app: flask-demo
    spec:
      containers:
        - name: flask-app
          image: <YOUR_DOCKERHUB_USERNAME>/flask-eks-demo:IMAGE_TAG_PLACEHOLDER
          ports:
            - containerPort: 5000
          env:
            - name: APP_VERSION
              value: "IMAGE_TAG_PLACEHOLDER"
          readinessProbe:
            httpGet:
              path: /
              port: 5000
            initialDelaySeconds: 5
            periodSeconds: 10
---
apiVersion: v1
kind: Service
metadata:
  name: flask-demo-service
spec:
  type: LoadBalancer
  selector:
    app: flask-demo
  ports:
    - protocol: TCP
      port: 80
      targetPort: 5000
```

---

## Part 3: Configure SonarQube Cloud & Jenkins Credentials

### 1. Create SonarQube Cloud Project

1. Log into [SonarQube Cloud](https://sonarcloud.io) and create a manual project inside your organization:
   - **Project key:** `flask-eks-ci-demo`
   - **Visibility:** `Public`
2. Ensure your SonarQube Cloud Webhook (`http://<JENKINS_PUBLIC_IP>:8080/sonarqube-webhook/`) is active.

### 2. Add Docker Hub & AWS Credentials in Jenkins

Navigate to **Manage Jenkins** > **Credentials** > **System** > **Global credentials** and add:

1. **Docker Hub Credential:**
   - **Kind:** `Username with password`
   - **Username:** `<YOUR_DOCKERHUB_USERNAME>`
   - **Password:** `<YOUR_DOCKERHUB_ACCESS_TOKEN>`
   - **ID:** `dockerhub-creds`
2. **AWS Credentials (for Amazon EKS `kubectl` access):**
   - **Kind:** `Secret text` (create two separate credentials):
     - **ID:** `aws-access-key-id` _(Secret: your IAM Access Key ID)_
     - **ID:** `aws-secret-access-key` _(Secret: your IAM Secret Access Key)_

---

## Part 4: Create the Containerized `Jenkinsfile`

Add **`Jenkinsfile`** to the root of your `flask-eks-ci-demo` repository. Update **`SONAR_ORG`**, **`DOCKERHUB_USER`**, **`AWS_REGION`**, and **`EKS_CLUSTER_NAME`** inside the `environment` block.

_(Note: Setting `agent { label 'docker-agent' }` at the top level ensures all stages share the exact same workspace on your Docker-enabled EC2 agent while spinning up isolated containers per stage)._

```groovy
pipeline {
    // Target your Ubuntu 24.04 EC2 agent that has Docker installed
    agent {
        label 'docker-agent'
    }

    environment {
        // SonarQube Cloud Settings
        SONAR_ORG        = '<YOUR_SONARCLOUD_ORG_KEY>'
        SONAR_PROJECT    = 'flask-eks-ci-demo'

        // Docker Hub Settings
        DOCKERHUB_USER   = '<YOUR_DOCKERHUB_USERNAME>'
        IMAGE_NAME       = "${DOCKERHUB_USER}/flask-eks-demo"
        IMAGE_TAG        = "1.0.${env.BUILD_NUMBER}"

        // Amazon EKS Settings
        AWS_REGION       = 'ap-south-1'
        EKS_CLUSTER_NAME = 'demo-eks-cluster'
    }

    stages {
        stage('1. Python Lint & Unit Tests (Container)') {
            agent {
                docker {
                    image 'python:3.12-slim'
                    reuseNode true
                }
            }
            steps {
                echo "Running Python syntax check & Pytest inside python:3.12-slim..."
                sh '''
                    pip install --no-cache-dir -r requirements.txt
                    python -m py_compile app.py test_app.py
                    pytest --junitxml=pytest-report.xml --cov=. --cov-report=xml:coverage.xml
                '''
            }
        }

        stage('2. SonarQube Cloud Static Analysis (Container)') {
            agent {
                docker {
                    image 'sonarsource/sonar-scanner-cli:latest'
                    args '-u root'
                    reuseNode true
                }
            }
            steps {
                echo 'Scanning Python source code & coverage.xml inside sonar-scanner-cli container...'
                withSonarQubeEnv('SonarCloud') {
                    sh """
                        sonar-scanner \
                          -Dsonar.organization=${SONAR_ORG} \
                          -Dsonar.projectKey=${SONAR_PROJECT} \
                          -Dsonar.sources=app.py \
                          -Dsonar.tests=test_app.py \
                          -Dsonar.python.version=3.12 \
                          -Dsonar.python.coverage.reportPaths=coverage.xml
                    """
                }
            }
        }

        stage('3. Quality Gate Verification') {
            steps {
                echo 'Waiting for SonarQube Cloud Quality Gate verdict...'
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('4. Build & Push Docker Image to Docker Hub') {
            steps {
                echo "Building and pushing ${IMAGE_NAME}:${IMAGE_TAG} to Docker Hub..."
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-creds',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh """
                        docker build -t ${IMAGE_NAME}:${IMAGE_TAG} -t ${IMAGE_NAME}:latest .
                        echo "\$DOCKER_PASS" | docker login -u "\$DOCKER_USER" --password-stdin
                        docker push ${IMAGE_NAME}:${IMAGE_TAG}
                        docker push ${IMAGE_NAME}:latest
                        docker logout
                    """
                }
            }
        }

        stage('5. Deploy to Amazon EKS (Containerized AWS CLI + kubectl)') {
            agent {
                docker {
                    // Official AWS CLI image with kubectl installed at runtime
                    image 'amazon/aws-cli:latest'
                    args '--entrypoint="" -u root'
                    reuseNode true
                }
            }
            steps {
                echo "Deploying ${IMAGE_NAME}:${IMAGE_TAG} to Amazon EKS (${EKS_CLUSTER_NAME})..."
                withCredentials([
                    string(credentialsId: 'aws-access-key-id', variable: 'AWS_ACCESS_KEY_ID'),
                    string(credentialsId: 'aws-secret-access-key', variable: 'AWS_SECRET_ACCESS_KEY')
                ]) {
                    sh """
                        # Install kubectl inside the ephemeral container
                        curl -sLO "https://k8s.io(curl -L -s https://k8s.io)/bin/linux/amd64/kubectl"
                        install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

                        export AWS_DEFAULT_REGION=${AWS_REGION}
                        aws eks update-kubeconfig --name ${EKS_CLUSTER_NAME} --region ${AWS_REGION}

                        # Inject the exact build image tag into the Kubernetes manifest
                        sed -i "s|IMAGE_TAG_PLACEHOLDER|${IMAGE_TAG}|g" k8s/deployment.yaml

                        # Apply Deployment & LoadBalancer Service
                        kubectl apply -f k8s/deployment.yaml
                        kubectl rollout status deployment/flask-demo-deployment --timeout=120s
                        kubectl get pods -l app=flask-demo
                        kubectl get svc flask-demo-service
                    """
                }
            }
        }
    }

    post {
        always {
            junit allowEmptyResults: true, testResults: 'pytest-report.xml'
        }
        success {
            echo "Successfully deployed ${IMAGE_NAME}:${IMAGE_TAG} to Amazon EKS!"
        }
        failure {
            echo 'Pipeline failed! Check Jenkins Console Output or SonarQube Quality Gate.'
        }
        cleanup {
            sh "docker rmi ${IMAGE_NAME}:${IMAGE_TAG} ${IMAGE_NAME}:latest || true"
            cleanWs()
        }
    }
}

```

## Part 5: Create & Run the Jenkins Pipeline

1. On your **Jenkins Dashboard**, click **+ New Item**, enter **`python-flask-eks-pipeline`**, select **Pipeline**, and click **OK**.
2. Under **Triggers**, check **GitHub hook trigger for GITScm polling**.
3. Under **Pipeline**:
   - **Definition:** `Pipeline script from SCM`
   - **SCM:** `Git`
   - **Repository URL:** `https://github.com<YOUR_USERNAME>/flask-eks-ci-demo.git`
   - **Credentials:** `github-pat-cred`
   - **Branch Specifier:** `*/main`
   - **Script Path:** `Jenkinsfile`
4. Click **Save** and click **Build Now**.

---

## Part 6: Verify the Live Application on Amazon EKS

1. **Verify SonarQube Cloud & Docker Hub:**
   - Open [SonarQube Cloud](https://sonarcloud.io) and verify your Python test coverage report and Quality Gate passed.
   - Check [Docker Hub](https://docker.com) to confirm tags `1.0.1` and `latest` were pushed.
2. **Test the Live EKS LoadBalancer Endpoint:**
   - Look at the end of Jenkins **Console Output** under `kubectl get svc flask-demo-service` to copy the **`EXTERNAL-IP`** (AWS ELB DNS name).
   - Test both Flask endpoints:

```bash
curl http://<EKS_EXTERNAL_IP>/
curl http://<EKS_EXTERNAL_IP>/add/15/27
```

Expected JSON output:

```json
{ "a": 15, "b": 27, "result": 42 }
```

---

## Troubleshooting & AWS Cost Cleanup

- **`docker: permission denied` on Agent:** Ensure the SSH user (`ubuntu`) is in the `docker` group (`sudo usermod -aG docker ubuntu`) and disconnect/reconnect the agent node in **Manage Jenkins > Nodes** so Jenkins opens a fresh SSH session with updated group permissions.
- **`--entrypoint=""` in Stage 5:** The official `amazon/aws-cli` image sets `aws` as its container entrypoint by default; `args '--entrypoint="" -u root'` overrides it so Jenkins can run standard shell scripts (`sh`) inside the container.
- **AWS Cost Reminder:** Amazon EKS control planes (~$0.10/hr), EC2 worker nodes, and AWS LoadBalancers incur continuous charges. Delete your Kubernetes service/deployment (`kubectl delete -f k8s/deployment.yaml`) and stop/terminate your EKS node group and EC2 instances when finished.
