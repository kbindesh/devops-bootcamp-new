# 🐳 Module 05: Docker & Containerization

Welcome to the **Docker** module of the DevOps Bootcamp! Over the next **7 hours**, you will provision Docker Engine on an **Amazon EC2 Ubuntu 24.04 LTS** instance and progress through building, persisting, networking, orchestrating, and hardening multi-container applications.

---

## 📋 EC2 Host Prerequisites

Before starting the labs, ensure your AWS environment is configured as follows:

- **Cloud Instance:** Amazon EC2 running **Ubuntu Server 24.04 LTS (Noble Numbat)** (`t3.small` or `t3.medium`, 20 GB gp2 EBS root volume)
- **EC2 Security Group Inbound Rules:**
  - `SSH` — TCP `22` (Source: Your IP)
  - `Custom TCP` — TCP `8080`, `8081`, `5000` (Source: `0.0.0.0/0` for testing containerized web services)
- **SSH Client:** Terminal, PowerShell, or VS Code Remote-SSH
- **Docker Hub Account:** Optional (used in Section `02-images` to push tagged images)

### ⚡ Quick Start (Sparse Checkout on EC2)

SSH into your Ubuntu 24.04 EC2 host and pull **only** the `05-docker` module from the bootcamp monorepo:

```bash
git clone --filter=blob:none --sparse https://github.com/kbindesh/devops-bootcamp.git
cd devops-bootcamp
git sparse-checkout set 05-docker
cd 05-docker
chmod +x scripts/*.sh capstone/*.sh
```

Begin with **[01-setup-and-basics](./01-setup-and-basics)** to install Docker Engine, or run `./scripts/check-prereqs.sh` if Docker is already installed.

---

## ⏱️ Lab Schedule & Section Index

| Hour       | Section Directory                                        | Labs Included                                                     | Key Concepts Covered                                                                                                  |
| :--------- | :------------------------------------------------------- | :---------------------------------------------------------------- | :-------------------------------------------------------------------------------------------------------------------- |
| **Hour 1** | [`01-setup-and-basics`](./01-setup-and-basics)           | `lab-01-install-ubuntu24`<br>`lab-02-container-lifecycle`         | Official Docker APT setup on Ubuntu 24.04, `docker` group permissions, `run`, `exec`, `logs`, `inspect`, port mapping |
| **Hour 2** | [`02-images`](./02-images)                               | `lab-01-first-dockerfile`<br>`lab-02-layer-caching-registry`      | `Dockerfile` instructions, `.dockerignore`, optimizing build cache layers, tagging & pushing to Docker Hub            |
| **Hour 3** | [`03-storage`](./03-storage)                             | `lab-01-named-volumes`<br>`lab-02-bind-mounts`                    | Ephemeral container filesystems, PostgreSQL data persistence via named volumes, live host bind mounts (`:ro`)         |
| **Hour 4** | [`04-networking`](./04-networking)                       | `lab-01-bridge-dns`<br>`lab-02-network-isolation`                 | Default vs. user-defined bridge networks, embedded container DNS, frontend/backend network isolation                  |
| **Hour 5** | [`05-compose`](./05-compose)                             | `lab-01-three-tier-stack`                                         | Declarative 3-tier stack (`compose.yaml`), `depends_on`, healthchecks, `.env` injection                               |
| **Hour 6** | [`06-optimization-security`](./06-optimization-security) | `lab-01-multistage-builds`<br>`lab-02-nonroot-vulnerability-scan` | Multi-stage builds, Alpine/minimal base images, non-root `USER`, CVE scanning with Docker Scout/Trivy                 |
| **Hour 7** | [`capstone`](./capstone)                                 | `broken-stack`                                                    | End-to-end troubleshooting of a broken multi-container stack (ports, volumes, DNS, and root permissions)              |

---

## 🗂️ Module Directory Structure

```text
05-docker/
├── README.md
├── scripts/
│   ├── install-docker-ubuntu24.sh            # Official Docker CE + Compose v2 installer for Ubuntu 24.04
│   ├── check-prereqs.sh                      # Verifies Docker daemon, non-root group, and EC2 ports
│   └── reset-env.sh                          # Cleans up containers, networks, and volumes between sections
├── 01-setup-and-basics/                      # Hour 1: EC2 setup & container lifecycle basics
│   ├── lab-01-install-ubuntu24/
│   └── lab-02-container-lifecycle/
├── 02-images/                                # Hour 2: Building, caching, and distributing images
│   ├── lab-01-first-dockerfile/
│   └── lab-02-layer-caching-registry/
├── 03-storage/                               # Hour 3: Persistent data & local development mounts
│   ├── lab-01-named-volumes/
│   └── lab-02-bind-mounts/
├── 04-networking/                            # Hour 4: Container communication & isolation
│   ├── lab-01-bridge-dns/
│   └── lab-02-network-isolation/
├── 05-compose/                               # Hour 5: Declarative multi-container stacks
│   └── lab-01-three-tier-stack/
├── 06-optimization-security/                 # Hour 6: Hardening & slimming production images
│   ├── lab-01-multistage-builds/
│   └── lab-02-nonroot-vulnerability-scan/
└── capstone/                                 # Hour 7: End-to-end troubleshooting challenge
    ├── broken-stack/
    ├── validate-capstone.sh
    └── README.md
```

---

## 🧹 Resetting Your Environment Between Sections

Run the cleanup script between lab sections to prevent port conflicts or leftover volumes:

```bash
./scripts/reset-env.sh
```

> ⚠️ **Warning:** `reset-env.sh` stops all running containers and removes unused images, networks, and volumes. Run this only on your dedicated training EC2 host.

---

## 🛠️ Essential Docker CLI Reference

| Action                                                           | Command                                     |
| :--------------------------------------------------------------- | :------------------------------------------ |
| Run container in background with port mapping                    | `docker run -d --name web -p 8080:80 nginx` |
| Open an interactive shell inside a running container             | `docker exec -it web sh`                    |
| Stream container logs                                            | `docker logs -f web`                        |
| Inspect container IP, mounts, and network config                 | `docker inspect web`                        |
| Build an image from current directory                            | `docker build -t myapp:1.0 .`               |
| Start a Compose stack in detached mode                           | `docker compose up -d --build`              |
| Tear down a Compose stack and remove volumes                     | `docker compose down -v`                    |
| Remove all stopped containers, unused networks & dangling images | `docker system prune -f`                    |

---

## 🎯 Capstone Acceptance Criteria

During **Hour 7 (`capstone/`)**, you will diagnose and repair a broken 3-tier application on your EC2 instance. Your solution is complete when:

1. All services start cleanly via `docker compose up -d`.
2. Application containers execute as a **non-root user**.
3. Database records persist across `docker compose down` and `docker compose up -d`.
4. Running `./capstone/validate-capstone.sh` passes all automated checks.
