# 🐳 Docker | Docker Engine | Docker Hub | Docker Compose

This module contains all the Docker lab exercises, sample applications, and setup scripts required to master Docker fundamentals, image optimization, persistent storage, container networking, and multi-container orchestration with Docker Compose on **AWS EC2 (Ubuntu 24.04 LTS)**.

---

## 📋 Table of Contents

- [Course Overview & Schedule](#-course-overview--schedule)
- [Prerequisites](#-prerequisites)
- [Environment Setup (AWS EC2 Ubuntu 24.04)](#-environment-setup-aws-ec2-ubuntu-2404)
- [Repository Structure](#-repository-structure)
- [Lab Modules Breakdown](#-lab-modules-breakdown)
- [Cleanup & Troubleshooting](#-cleanup--troubleshooting)

---

## ⏱️ Course Overview & Schedule

This intensive 8-hour workshop is divided into **5 hands-on modules**, dedicating focused time to core container mechanics, storage, networking, and a multi-container capstone project.

| Time Block    | Module                                                                   | Focus Area               | Key Hands-On Deliverables                                                                          |
| :------------ | :----------------------------------------------------------------------- | :----------------------- | :------------------------------------------------------------------------------------------------- |
| **Hours 1–2** | [`module-01-basics-and-cli`](./module-01-basics-and-cli)                 | **Containers & CLI**     | Lifecycle management, `exec`, `logs`, `inspect`, resource limits, and debugging broken containers. |
| **Hours 3–4** | [`module-02-dockerfiles-and-images`](./module-02-dockerfiles-and-images) | **Images & Dockerfiles** | Layer caching, multi-stage builds (Go/Python), Docker Hub publishing, and non-root security.       |
| **Hour 5**    | [`module-03-docker-storage`](./module-03-docker-storage)                 | **Docker Storage**       | Bind mounts for live dev, named volumes for PostgreSQL, and `tmpfs` for runtime secrets.           |
| **Hour 6**    | [`module-04-docker-networking`](./module-04-docker-networking)           | **Docker Networking**    | Custom bridge networks, embedded DNS discovery, and frontend/backend network isolation.            |
| **Hours 7–8** | [`module-05-docker-compose`](./module-05-docker-compose)                 | **Docker Compose**       | Orchestrating and scaling a 3-tier app (Nginx + Node.js + Postgres) with healthchecks.             |

---

## ✅ Prerequisites

Before starting the labs, ensure you have:

1. **AWS Account:** Ability to launch an EC2 instance (`t3.small` or `t3.medium` recommended, minimum `20 GB` EBS gp3 storage).
2. **Docker Hub Account:** Free account at [https://docker.com](https://docker.com) for pulling base images and pushing custom builds.
3. **SSH Client:** Terminal access to connect to your EC2 instance.

---

## 🚀 Environment Setup (AWS EC2 Ubuntu 24.04)

### Step 1: Configure EC2 Security Group

Ensure your EC2 Security Group allows the following **Inbound Rules**:

| Type                  | Protocol | Port Range        | Source           | Purpose                                  |
| :-------------------- | :------- | :---------------- | :--------------- | :--------------------------------------- |
| **SSH**               | TCP      | `22`              | My IP            | Terminal access to EC2                   |
| **HTTP / Custom TCP** | TCP      | `80`, `8080–8090` | Anywhere / My IP | Accessing containerized web applications |

### Step 2: Install Docker Engine & Compose

SSH into your Ubuntu 24.04 EC2 instance, clone this repository, and run the setup script:

```bash
git clone https://github.com<your-username>/docker-8hr-bootcamp.git
cd docker-8hr-bootcamp
chmod +x setup-scripts/ec2-docker-setup.sh
./setup-scripts/ec2-docker-setup.sh
```

> **Note:** Log out and log back into your SSH session after running the script so your `ubuntu` user picks up the new `docker` group permissions.

### Step 3: Verify Installation

Run the following commands to verify Docker Engine and Docker Compose are working:

```bash
docker --version
docker compose version
docker run --rm hello-world
```

---

## 📂 Repository Structure

```text
docker/
├── README.md                          # Course guide & setup instructions
├── setup-scripts/                     # EC2 provisioning & lab cleanup utilities
├── module-01-basics-and-cli/          # Hours 1–2: Container lifecycle & debugging
├── module-02-dockerfiles-and-images/  # Hours 3–4: Image optimization & security
├── module-03-docker-storage/          # Hour 5: Volumes, bind mounts, & tmpfs
├── module-04-docker-networking/       # Hour 6: Bridge networks, DNS, & isolation
└── module-05-docker-compose/          # Hours 7–8: Multi-container 3-tier stack
```

---

## 🧪 Lab Modules Breakdown

### 🔹 Module 01: Docker Basics & CLI (Hours 1–2)

- Pull and run official images (`nginx`, `alpine`, `ubuntu`) in foreground and detached modes.
- Inspect container processes, logs, resource usage (`docker stats`), and JSON metadata (`docker inspect`).
- Apply CPU and memory limits (`--memory`, `--cpus`).
- **Challenge:** Diagnose and fix a crashing container in `module-01-basics-and-cli/troubleshooting-exercise`.

### 🔹 Module 02: Dockerfiles & Image Optimization (Hours 3–4)

- Understand union filesystems, image layers, and build-cache invalidation.
- Compare a ~800MB standard build against a **~15MB multi-stage Go binary image**.
- Tag and push custom images to your Docker Hub registry.
- Harden containers using `USER` (non-root), `.dockerignore`, and minimal base images.

### 🔹 Module 03: Docker Storage (Hour 5)

- **Bind Mounts:** Live-reload local HTML/code changes inside an Nginx container.
- **Named Volumes:** Persist PostgreSQL database records across container removal and recreation, plus volume backup/restore workflows.
- **`tmpfs` Mounts:** Store sensitive runtime tokens in host RAM so they are never written to disk.

### 🔹 Module 04: Docker Networking (Hour 6)

- Contrast the default `bridge` network with user-defined bridge networks (automatic DNS resolution by container name).
- Connect a Python API container to a Redis container using service hostnames.
- Isolate a database tier on an internal network unreachable from the public frontend container.
- Debug network connectivity and port bindings using a `nicolaka/netshoot` sidecar container.

### 🔹 Module 05: Docker Compose (Hours 7–8)

- Translate complex `docker run` commands into a declarative `docker-compose.yml`.
- Orchestrate an **Nginx reverse proxy**, **Node.js backend**, and **PostgreSQL database** with `depends_on` and custom `healthcheck` probes.
- Manage environment variables cleanly with `.env` files and scale stateless backend replicas.

---

## 🧹 Cleanup & Troubleshooting

To reset your environment between modules and reclaim disk space on your EC2 instance, run:

```bash
chmod +x setup-scripts/cleanup-env.sh
./setup-scripts/cleanup-env.sh
```

**Common Issues:**

- **`permission denied while trying to connect to the Docker daemon socket`**: Ensure your user is in the `docker` group (`sudo usermod -aG docker $USER`) and restart your SSH session.
- **EC2 Disk Full during image builds**: Run `docker system prune -af --volumes` to clear unused build cache, stopped containers, and dangling images.
