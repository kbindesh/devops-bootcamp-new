# 🚀 Hands-On DevOps Engineering Bootcamp

Welcome to the official repository for the **50-Hour DevOps Engineering Bootcamp**. This program is designed to take you from foundational Linux administration to building automated, observable, and scalable cloud-native infrastructure on AWS.

---

## 🏗️ End-to-End Bootcamp Architecture

Throughout this bootcamp, you will build, test, secure, deploy, and monitor an application across an integrated 8-stage DevOps pipeline:

```text
[01. Git & GitHub] ──► [02. Maven] ──► [03. SonarQube] ──► [04. Jenkins CI/CD]
                                                                    │
                                                                    ▼
[08. Prometheus & Grafana] ◄── [07. Terraform] ◄── [06. Kubernetes] ◄── [05. Docker]
```

---

## 🛠️ Tech Stack Covered

- **Operating System:** Linux (Amazon Linux/Ubuntu)

- **Version Control:** Git, GitHub (Branching, PR Workflows, Webhooks)
- **Cloud Platform:** AWS (IAM, VPC, EC2, ELB, ASG, S3, EBS, EFS, ECR, EKS, CloudWatch, CloudTrail)
- **Build & CI/CD:** Apache Maven, Jenkins (Declarative & Multibranch Pipelines), SonarQube
- **Containerization:** Docker, Docker Compose (Multi-stage builds)
- **Orchestration:** Kubernetes (Deployments, Services, ConfigMaps, Secrets, HPA)
- **Infrastructure as Code (IaC):** Terraform (Resources, State Management, Modules)
- **Observability:** Prometheus, Node Exporter, Alertmanager, Grafana

---

## 📋 Prerequisites

Before Day 1, complete the setup instructions in [`00-prerequisites-and-setup/`](./00-prerequisites-and-setup/):

1. **System Requirements:** Laptop with at least **8 GB RAM** (16 GB recommended) and **30 GB free disk space**.
2. **Local Environment:** Ubuntu 22.04+ / Windows 10+ / macOS.

---

## 🗓️ Curriculum & Schedule

| Module                                        | Topic                                             |   Duration   | Key Hands-On Labs & Deliverables                                                                                                                    |
| :-------------------------------------------- | :------------------------------------------------ | :----------: | :-------------------------------------------------------------------------------------------------------------------------------------------------- |
| **[00](./00-prerequisites-and-setup/)**       | **Environment Setup & Cloud Hygiene**             |    2 Hrs     | Create AWS Account, AWS CLI setup, AWS IAM non-root user, MFA & billing alerts                                                                      |
| **[01](./01-linux-essentials/)**              | **Linux Essentials**                              |    6 Hrs     | File system, File and Process Management, Users, Permissions, systemd, networking tools (`ss`, `curl`, `dig`), automated server health-check script |
| **[02](./02-git-and-github/)**                | **Git & GitHub Collaboration**                    |    4 Hrs     | Git Workflow, Branches, Branching strategies, rebasing, resolving merge conflicts, PR review workflows                                              |
| **[03](./03-aws-cloud-fundamentals/)**        | **AWS Core Infrastructure**                       |    8 Hrs     | Custom VPC (Public/Private subnets, NAT, IGW), IAM roles, EC2, ALB + Auto Scaling Group                                                             |
| **[04](./04-build-and-ci-maven-jenkins/)**    | **Build Automation & CI/CD with Maven & Jenkins** |    8 Hrs     | Maven build lifecycle, Jenkins server setup, GitHub webhooks, Plugins, Credentials, Pipelines, Declarative `Jenkinsfile`                            |
| **[05](./05-containers-with-docker/)**        | **Containerization with Docker**                  |    6 Hrs     | Container Lifecycel, Custom Dockerfiles, multi-stage builds, container networking, storage, multi-service using Docker Compose                      |
| **[06](./06-orchestration-with-kubernetes/)** | **Containers Orchestration with Kubernetes**      |    8 Hrs     | Pods, Deployments, Services, ConfigMaps, Secrets, Namespaces, PV, HPA                                                                               |
| **[07](./07-iac-with-terraform/)**            | **IaC with Terraform**                            |    4 Hrs     | Resources, Providers, Variables, remote state with S3, reusable VPC/EC2 modules                                                                     |
| **[08](./08-monitoring-prometheus-grafana/)** | **Monitoring with Prometheus & Grafana**          |    4 Hrs     | Prometheus scraping, Node Exporter, PromQL queries, Grafana dashboards, Alertmanager                                                                |
| **[09](./09-capstone-project/)**              | **Capstone Project**                              | _Integrated_ | Full pipeline: Git Push → GitHub → Jenkins Build → Docker Image → ECR → EKS Deploy → Grafana Monitoring                                             |

---

## 🔄 How to Use This Repository (Trainee Workflow)

To practice real-world Git workflows throughout the bootcamp, **do not work directly on `main`**:

1. **Fork** this repository to your personal GitHub account.
2. **Clone** your fork locally:
   ```bash
   git clone https://github.com/kbindesh/devops-bootcamp.git
   cd devops-bootcamp
   ```
3. **Create a feature branch** for each module before starting its labs:
   ```bash
   git checkout -b lab/01-linux-essentials
   ```
4. **Commit & Push** your completed scripts, Dockerfiles, and manifests regularly:
   ```bash
   git add .
   git commit -m "Complete Linux server health-check assignment"
   git push origin lab/01-linux-essentials
   ```
5. Open a **Pull Request** against your `main` branch (or the cohort review branch) for trainer feedback.

---

## 💰 AWS Cost Management Rules (Important!)

Running cloud resources outside lab hours can incur charges. Follow these rules after **every** AWS, Terraform, and Kubernetes session:

- ✅ Always run `terraform destroy` inside each Terraform lab folder once verified.
- ✅ Delete active **NAT Gateways**, **Application Load Balancers (ALBs)**, and **EKS Clusters** before logging off for the day.
- ✅ Stop or terminate unused **EC2 instances**.
- ✅ Check the **AWS Billing Dashboard** every Friday to confirm zero unexpected charges.

---

## 🏆 Capstone Project & Graduation Criteria

To earn your bootcamp completion sign-off, your final repository must demonstrate:

1. **Infrastructure Provisioning:** AWS VPC, ECR, and EKS cluster provisioned cleanly via Terraform using remote state.
2. **Automated CI/CD:** A Jenkins pipeline triggered by GitHub that builds a Java/Maven app, runs unit tests, builds a multi-stage Docker image, and pushes it to AWS ECR.
3. **Kubernetes Deployment:** Zero-downtime rolling deployment to EKS with health probes, resource limits, and external access via Service/Ingress.
4. **Live Observability:** Prometheus collecting cluster/application metrics and a Grafana dashboard displaying CPU, memory, and HTTP request latency.

---

## 🤝 Need Help?

- Check the `troubleshooting.md` notes inside each module folder.
- Open a **GitHub Issue** in this repository with error logs and the exact command you ran.
