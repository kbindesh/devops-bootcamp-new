# Hands-On Lab: Docker Storage & Data Persistence for DevOps

This hands-on lab guides DevOps engineers through ephemeral container filesystems, named volumes, bind mounts, `tmpfs` mounts, and volume backup/restore workflows.

## Lab Overview & Prerequisites

- **Objective:** Understand how Docker manages data persistence and choose the right mount type for production workloads.
- **Prerequisites:** A Linux terminal or WSL2 with [Docker Engine](https://docker.com) installed and running.
- **Estimated Time:** 30 minutes

| Mount Type          | Storage Location           | Lifecycle                 | Best Use Case                |
| :------------------ | :------------------------- | :------------------------ | :--------------------------- |
| **Container Layer** | Docker writable layer      | Dies with the container   | Temporary scratch files      |
| **Named Volume**    | `/var/lib/docker/volumes/` | Persists independently    | Databases, stateful apps     |
| **Bind Mount**      | Any host directory path    | Managed by host OS        | Config files, local dev code |
| **tmpfs Mount**     | Host system RAM            | Cleared on container stop | Secrets, sensitive tokens    |

---

## Task 1: Prove Ephemeral Container Storage

Verify that data written inside a container's default writable layer disappears when the container is removed.

1. Run an Alpine container and create a file inside it:

   ```bash
   docker run --name ephemeral-test alpine sh -c "echo 'temporary data' > /tmp/test.txt && cat /tmp/test.txt"
   ```

2. Remove the container and start a new one from the same image:

   ```bash
   docker rm ephemeral-test
   docker run --rm alpine cat /tmp/test.txt
   ```

3. **Expected Result:** You will see `cat: can't open '/tmp/test.txt': No such file or directory`.

---

## Task 2: Persist Database State with Named Volumes

Named volumes are the standard DevOps approach for stateful workloads like databases because Docker manages their lifecycle and permissions.

1. Create a named volume:

   ```bash
   docker volume create app-db-data
   docker volume inspect app-db-data
   ```

2. Launch a PostgreSQL container attached to the volume:

   ```bash
   docker run -d \
     --name pg-prod \
     -e POSTGRES_PASSWORD=secretpass \
     -v app-db-data:/var/lib/postgresql/data \
     postgres:16-alpine
   ```

3. Wait 5 seconds, then create a table and insert a record:

   ```bash
   docker exec -it pg-prod psql -U postgres -c "CREATE TABLE deployments (id SERIAL, env TEXT); INSERT INTO deployments (env) VALUES ('production');"
   ```

4. Destroy the container completely, then spin up a replacement container using the same volume:

   ```bash
   docker rm -f pg-prod
   docker run -d \
     --name pg-recovered \
     -e POSTGRES_PASSWORD=secretpass \
     -v app-db-data:/var/lib/postgresql/data \
     postgres:16-alpine
   ```

5. Verify your data survived container replacement:

   ```bash
   docker exec -it pg-recovered psql -U postgres -c "SELECT * FROM deployments;"
   ```

---

## Task 3: Inject Configuration via Read-Only Bind Mounts

Bind mounts map an exact host path into a container. Mounting configurations as read-only (`:ro` / `readonly`) prevents compromised containers from altering host files.

1. Create a local directory and a custom Nginx HTML file on your host:

   ```bash
   mkdir -p ~/docker-storage-lab/html
   echo "<h1>Deployed via Read-Only Bind Mount</h1>" > ~/docker-storage-lab/html/index.html
   ```

2. Start an Nginx container with a read-only bind mount:

   ```bash
   docker run -d \
     --name web-bind \
     -p 8085:80 \
     --mount type=bind,source="\$HOME/docker-storage-lab/html",target=/usr/share/nginx/html,readonly \
     nginx:alpine
   ```

3. Test the endpoint and verify write protection inside the container:

   ```bash
   curl http://localhost:8085
   docker exec web-bind sh -c "echo 'hack' > /usr/share/nginx/html/index.html"
   ```

4. **Expected Result:** `curl` outputs your heading, and the `docker exec` command fails with `Read-only file system`.

---

## Task 4: Store Sensitive Data in Memory (`tmpfs`)

Use `tmpfs` mounts when an application requires sensitive files that must never touch disk.

1. Run a container with a 16MB `tmpfs` mount at `/app/secrets`:

   ```bash
   docker run -d \
     --name secret-worker \
     --tmpfs /app/secrets:rw,noexec,nosuid,size=16m \
     alpine sleep 3600
   ```

2. Write a token to `/app/secrets` and check the mount table:

   ```bash
   docker exec secret-worker sh -c "echo 'API_TOKEN=998877' > /app/secrets/token && df -h /app/secrets"
   ```

3. Restart the container and check if the secret remains:

   ```bash
   docker restart secret-worker
   docker exec secret-worker ls -la /app/secrets
   ```

4. **Expected Result:** The `/app/secrets` directory is empty after restart because RAM storage was wiped.

---

## Task 5: Backup and Restore a Docker Volume

In production, DevOps engineers back up named volumes by mounting them into a short-lived utility container alongside a host backup directory.

1. Create a compressed tarball backup of your `app-db-data` volume:

   ```bash
   mkdir -p ~/docker-storage-lab/backups
   docker run --rm \
     -v app-db-data:/source:ro \
     -v ~/docker-storage-lab/backups:/backup \
     alpine tar czf /backup/pg-backup.tar.gz -C /source .
   ```

2. Verify the archive exists on your host:

   ```bash
   ls -lh ~/docker-storage-lab/backups/pg-backup.tar.gz
   ```

3. Create a fresh volume and restore the archive into it:

   ```bash
   docker volume create app-db-restored
   docker run --rm \
     -v app-db-restored:/target \
     -v ~/docker-storage-lab/backups:/backup:ro \
     alpine tar xzf /backup/pg-backup.tar.gz -C /target
   ```

---

## Task 6: Lab Cleanup

Remove all containers, volumes, and temporary directories created during this exercise:

```bash
docker rm -f pg-recovered web-bind secret-worker
docker volume rm app-db-data app-db-restored
rm -rf ~/docker-storage-lab
```
