# Lab 01: Multi-Container 3-Tier Stack with Docker Compose

**Module:** `05-compose`  
**Duration:** 50 Minutes  
**Goal:** Replace manual `docker run`, `docker network`, and `docker volume` commands with a single declarative `compose.yaml` file orchestrating an Nginx frontend, a Python Flask API, and a PostgreSQL database with healthchecks and network isolation.

---

## Architecture Overview

```text
[EC2 Port 8080] ──► [frontend (Nginx)] ──(frontend-net)──► [backend (Flask)] ──(backend-net)──► [db (Postgres)]
                                                                                                      │
                                                                                               [db-data volume]
```

---

## Prerequisites

1. Docker Engine with Buildx 0.18 or above
2. Docker Compose (v2)
3. Git

---

## Step 1: Configure Environment Variables (`.env`)

Navigate to the lab directory and create your `.env` file from `.env.example`:

```bash
cd ~/devops-bootcamp/05-docker/05-compose/lab-01-three-tier-stack
cp .env.example .env
cat .env
```

> 💡 **Best Practice:** Never commit `.env` files containing real passwords to Git. Always commit `.env.example` with placeholder values instead.

---

## Step 2: Complete the `compose.yaml` File

Open `compose.yaml` (`nano compose.yaml`) and complete the five `TODO` sections:

1. **`depends_on` with `service_healthy`:** Ensure `backend` waits until `db` passes its healthcheck—not just when the container starts.
2. **Dual-network attachment:** Connect `backend` to both `frontend-net` and `backend-net` so it can receive traffic from `frontend` and query `db`.
3. **Named volume mount:** Mount `db-data:/var/lib/postgresql/data` on `db`.
4. **Database `healthcheck`:** Use `["CMD-SHELL", "pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB}"]`.
5. **Top-level `volumes` block:** Declare `db-data:`.

> _(Compare against `compose.solution.yaml` if you need a reference.)_

---

## Step 3: Build & Launch the Entire Stack

1. Build all images and start the 3 services in detached mode:

   ```bash
   docker compose up -d --build
   ```

2. Monitor service health status until `db` shows `(healthy)`:

   ```bash
   docker compose ps
   ```

3. View aggregated logs across all containers (press `Ctrl + C` to exit):
   ```bash
   docker compose logs -f
   ```

---

## Step 4: Test the 3-Tier Application & Persistence

1. Query the API through the Nginx reverse proxy on port `8080`:

   ```bash
   curl http://localhost:8080/api/status
   ```

   Run it 3 times—watch `total_persisted_visits` increment (`1`, `2`, `3`)!

2. **Browser Check:** Open `http://<YOUR-EC2-PUBLIC-IP>:8080` and click **"Test Backend & Database Connection"**.

3. **Verify Volume Persistence:** Tear down the containers and networks (without `-v`), then bring them back up:
   ```bash
   docker compose down
   docker compose up -d
   curl http://localhost:8080/api/status
   ```
   > ✅ **Success:** `total_persisted_visits` continues incrementing (`4`, `5`...) because `db-data` survived `docker compose down`!

---

## Step 5: Full Cleanup

Remove containers, networks, **and** the named volume (`-v`):

```bash
docker compose down -v
```

---

## ✅ Module 05 Complete!

- You orchestrated a 3-tier application declaratively with `compose.yaml`.
- You combined **custom builds**, **`.env` secrets**, **healthcheck startup ordering**, **network segmentation**, and **named volumes** in one workflow.
