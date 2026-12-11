# Lab 02: Multi-Network Segmentation & Isolation

**Module:** `04-networking`  
**Duration:** 20 Minutes  
**Goal:** Implement defense-in-depth networking by placing a reverse proxy on a `frontend-net`, a database on an isolated `backend-net`, and connecting a middleware API container to **both** networks so the frontend can never directly reach the database.

---

## Architecture You Will Build

```text
[EC2 Port 8080] ──► [nginx-proxy] ──(frontend-net)──► [middleware-api] ──(backend-net)──► [isolated-db]
                         │                                                                      ▲
                         └────────────────── ❌ BLOCKED (Different Networks) ───────────────────┘
```

---

## Step 1: Create Two Isolated Bridge Networks

```bash
docker network create frontend-net
docker network create backend-net
```

---

## Step 2: Launch Services in Their Respective Tiers

1. Start `isolated-db` attached **only** to `backend-net`:

   ```bash
   docker run -d \
     --name isolated-db \
     --network backend-net \
     -e POSTGRES_PASSWORD=secretpass \
     postgres:16-alpine
   ```

2. Start `nginx-proxy` attached **only** to `frontend-net`:

   ```bash
   docker run -d \
     --name nginx-proxy \
     --network frontend-net \
     -p 8080:80 \
     nginx:alpine
   ```

3. Start `middleware-api` initially on `frontend-net`:

   ```bash
   docker run -d \
     --name middleware-api \
     --network frontend-net \
     alpine sleep 3600
   ```

4. Connect `middleware-api` to `backend-net` as well using `docker network connect`:
   ```bash
   docker network connect backend-net middleware-api
   ```

---

## Step 3: Verify Network Segmentation

1. Confirm `middleware-api` can reach **both** `nginx-proxy` (frontend) and `isolated-db` (backend):

   ```bash
   docker exec middleware-api ping -c 2 nginx-proxy
   docker exec middleware-api ping -c 2 isolated-db
   ```

   > ✅ **Success:** Both pings succeed because `middleware-api` has network interfaces in both bridge networks.

2. Now verify that `nginx-proxy` **cannot** reach `isolated-db`:

   ```bash
   docker exec nginx-proxy ping -c 2 isolated-db
   ```

   > 🔒 **Security Verified:** `ping: bad address 'isolated-db'`. Even if an attacker compromises the public-facing Nginx container, they have zero network path to the database container.

3. Inspect `middleware-api` to see its two separate IP addresses across both networks:
   ```bash
   docker inspect -f '{{range k, v := .NetworkSettings.Networks}}{{k: v.IPAddress}} | {{end}}' middleware-api
   ```

---

## Step 4: Clean Up

```bash
docker rm -f nginx-proxy middleware-api isolated-db
docker network rm frontend-net backend-net
```

---

## ✅ Module 04 Complete!

- You understand Docker's embedded DNS (`127.0.0.11`) on custom bridge networks.
- You can segment multi-tier applications across isolated networks using `docker network create` and `docker network connect`.
