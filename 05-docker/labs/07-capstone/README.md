# Hour 7 Capstone: Production Troubleshooting Challenge

**Duration:** 60 Minutes  
**Goal:** Diagnose and fix a broken 3-tier web application (`frontend` + `backend` + `db`) on your Ubuntu 24.04 EC2 instance so it passes every functional, security, and persistence requirement.

---

## Scenario

A junior developer pushed a containerized 3-tier stack into `capstone/broken-stack/`, but it fails to serve traffic, cannot connect to the database, violates container security policies, and loses data on restarts.

Your job is to inspect the codebase, debug the running containers, fix all issues, and pass the automated grading script.

---

## Step 1: Reproduce the Failure

1. Navigate to the broken stack directory and start the containers:

   ```bash
   cd ~/devops-bootcamp/05-docker/capstone/broken-stack
   docker compose up -d --build
   ```

2. Test the application on port `8080`:

   ```bash
   curl -i http://localhost:8080
   curl -i http://localhost:8080/api/records
   ```

3. Use your debugging toolkit (`docker compose ps`, `docker compose logs`, `docker inspect`, `docker exec`) to identify every issue.

---

## Acceptance Criteria

Your solution is complete when all **5** requirements are met:

1. **Frontend Reachability:** `http://<EC2-PUBLIC-IP>:8080` loads the HTML dashboard cleanly.
2. **Reverse Proxy & API Routing:** `http://localhost:8080/api/records` routes through Nginx to the Flask backend and returns HTTP `200` with `"status": "ok"`.
3. **Network Isolation:** `frontend` and `db` remain on separate networks (`frontend` cannot reach `db` directly; only `backend` bridges both networks).
4. **Non-Root Security:** The `backend` container executes as a non-root user (`UID != 0`).
5. **Data Persistence:** Records in PostgreSQL survive `docker compose down` followed by `docker compose up -d`.

---

## Step 2: Validate Your Fix

Once you have applied your fixes and rebuilt the stack (`docker compose up -d --build`), run the automated verification script from the `capstone/` folder:

```bash
cd ~/devops-bootcamp/05-docker/capstone
./validate-capstone.sh
```

> 🏆 **Completion:** When `./validate-capstone.sh` reports **6 passed, 0 failed**, you have completed the Docker Bootcamp!
