# Lab 01: Container Ephemerality & Named Volumes

**Module:** `03-storage`  
**Duration:** 30 Minutes  
**Goal:** Prove that a container's writable layer is ephemeral, then configure a Docker **Named Volume** so PostgreSQL database records survive container deletion and recreation.

---

## Step 1: Prove Container Filesystems Are Ephemeral

By default, any file created inside a running container lives in its thin writable layer and vanishes permanently when the container is removed.

1. Run an Alpine container and write a file inside `/tmp`:

   ```bash
   docker run --name ephemeral-test alpine sh -c "echo 'Temporary data' > /tmp/secret.txt && cat /tmp/secret.txt"
   ```

2. Remove the container:

   ```bash
   docker rm ephemeral-test
   ```

3. Start a brand-new container from the same image and look for the file:
   ```bash
   docker run --rm alpine cat /tmp/secret.txt
   ```
   > ❌ **Result:** `cat: can't open '/tmp/secret.txt': No such file or directory`. Never store database files or user uploads inside a container's default filesystem!

---

## Step 2: Create & Inspect a Docker Named Volume

Named volumes are managed directly by Docker on the host filesystem (`/var/lib/docker/volumes/`) and exist independently of any container's lifecycle.

1. Create a named volume called `pgdata`:

   ```bash
   docker volume create pgdata
   ```

2. List volumes and inspect its host mountpoint:
   ```bash
   docker volume ls
   docker volume inspect pgdata
   ```

---

## Step 3: Run PostgreSQL Attached to the Named Volume

Navigate to the lab directory so we can mount our `init.sql` seed script:

```bash
cd ~/devops-bootcamp/05-docker/03-storage/lab-01-named-volumes
```

1. Start a PostgreSQL 16 container (`postgres-db`) using `-v pgdata:/var/lib/postgresql/data`:

   ```bash
   docker run -d \
     --name postgres-db \
     -e POSTGRES_USER=admin \
     -e POSTGRES_PASSWORD=secretpass \
     -e POSTGRES_DB=bootcamp \
     -v pgdata:/var/lib/postgresql/data \
     -v "\$(pwd)/init.sql":/docker-entrypoint-initdb.d/init.sql \
     postgres:16-alpine
   ```

2. Wait 5 seconds for database initialization, then query the seeded records:

   ```bash
   docker exec -it postgres-db psql -U admin -d bootcamp -c "SELECT * FROM bootcamp_students;"
   ```

3. Insert a new record directly into the database:
   ```bash
   docker exec -it postgres-db psql -U admin -d bootcamp -c "INSERT INTO bootcamp_students (student_name, module_completed) VALUES ('Charlie', '03-storage');"
   ```

---

## Step 4: Verify Persistence Across Container Deletion

1. **Destroy** the `postgres-db` container completely:

   ```bash
   docker rm -f postgres-db
   ```

2. Confirm the `pgdata` volume still exists even though the container is gone:

   ```bash
   docker volume ls
   ```

3. Spin up a **new** PostgreSQL container (`postgres-db-v2`) attached to the same `pgdata` volume (notice we don't even need `init.sql` this time because the database files already exist in `pgdata`):

   ```bash
   docker run -d \
     --name postgres-db-v2 \
     -e POSTGRES_USER=admin \
     -e POSTGRES_PASSWORD=secretpass \
     -e POSTGRES_DB=bootcamp \
     -v pgdata:/var/lib/postgresql/data \
     postgres:16-alpine
   ```

4. Query the table again:

   ```bash
   docker exec -it postgres-db-v2 psql -U admin -d bootcamp -c "SELECT * FROM bootcamp_students;"
   ```

   > ✅ **Success:** All three rows—including `'Charlie'`—are intact!

5. Clean up the container and volume before moving to Lab 02:
   ```bash
   docker rm -f postgres-db-v2
   docker volume rm pgdata
   ```

---

## ✅ Lab Checkpoint

- You demonstrated why container writable layers cannot hold stateful data.
- You persisted PostgreSQL records across container deletion using a Docker **Named Volume**.
