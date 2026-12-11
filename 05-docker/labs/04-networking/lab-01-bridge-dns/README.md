# Lab 01: Default vs. Custom Bridge Networks & Container DNS

**Module:** `04-networking`  
**Duration:** 30 Minutes  
**Goal:** Understand why Docker's default `bridge` network lacks automatic name resolution, then create a **user-defined bridge network** so a Python Flask API can communicate with a PostgreSQL container using its container name as a DNS hostname.

---

## Step 1: Observe the Limitation of the Default `bridge` Network

When you run `docker run` without `--network`, Docker attaches containers to the default `bridge` network (`172.17.0.0/16`). Containers on the default bridge can ping each other by **IP address**, but **cannot resolve container names**.

1. Start two lightweight Alpine containers on the default bridge network:

   ```bash
   docker run -d --name box1 alpine sleep 3600
   docker run -d --name box2 alpine sleep 3600
   ```

2. Try pinging `box2` by name from inside `box1`:

   ```bash
   docker exec box1 ping -c 2 box2
   ```

   > ❌ **Result:** `ping: bad address 'box2'`. Hardcoding container IP addresses in production is an anti-pattern because IPs change every time a container restarts.

3. Clean up both containers:
   ```bash
   docker rm -f box1 box2
   ```

---

## Step 2: Create a User-Defined Bridge Network

User-defined bridge networks include Docker's **embedded DNS server (`127.0.0.11`)**, allowing containers on the same network to discover each other automatically by container name.

1. Create a custom bridge network named `app-net`:

   ```bash
   docker network create app-net
   ```

2. Inspect the subnet and gateway assigned to `app-net`:
   ```bash
   docker network inspect app-net
   ```

---

## Step 3: Connect PostgreSQL & Python API via `app-net`

Navigate to the lab directory:

```bash
cd ~/devops-bootcamp/05-docker/04-networking/lab-01-bridge-dns
```

1. Start a PostgreSQL container attached to `app-net` with the name `postgres-db` (notice we do **not** publish `-p 5432:5432` to the EC2 host—only containers inside `app-net` need access):

   ```bash
   docker run -d \
     --name postgres-db \
     --network app-net \
     -e POSTGRES_USER=admin \
     -e POSTGRES_PASSWORD=secretpass \
     -e POSTGRES_DB=bootcamp \
     postgres:16-alpine
   ```

2. Build the Python API image from `api/`:

   ```bash
   docker build -t net-api:1.0 ./api
   ```

3. Run the API container on the **same** `app-net` network, passing `DB_HOST=postgres-db` and publishing port `5000` to your EC2 instance:
   ```bash
   docker run -d \
     --name backend-api \
     --network app-net \
     -p 5000:5000 \
     -e DB_HOST=postgres-db \
     net-api:1.0
   ```

---

## Step 4: Verify Container DNS Resolution

1. Call the `/db-check` endpoint on your EC2 host:

   ```bash
   curl http://localhost:5000/db-check
   ```

   > ✅ **Success:** You should receive `"status": "connected"` along with the live PostgreSQL version string—proving `backend-api` resolved `postgres-db` over `app-net`!

2. Verify Docker's internal DNS resolver directly inside `backend-api`:

   ```bash
   docker exec backend-api cat /etc/resolv.conf
   ```

   Notice `nameserver 127.0.0.11`—Docker's built-in DNS engine.

3. Clean up before Lab 02:
   ```bash
   docker rm -f backend-api postgres-db
   docker network rm app-net
   ```

---

## ✅ Lab Checkpoint

- You know why custom bridge networks are preferred over the default `bridge` network.
- You connected an API container to a database container using hostname-based DNS without exposing database ports to the public EC2 host.
