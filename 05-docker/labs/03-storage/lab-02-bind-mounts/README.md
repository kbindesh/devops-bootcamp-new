# Lab 02: Host Bind Mounts & Read-Only Flags

**Module:** `03-storage`  
**Duration:** 20 Minutes  
**Goal:** Map a host directory directly into a container using a **Bind Mount** for instant live code reloads during development, and enforce security with the read-only (`:ro`) mount option.

---

## Named Volumes vs. Bind Mounts

| Feature           | Named Volume (`-v pgdata:/data`)          | Bind Mount (`-v /host/path:/container/path`) |
| :---------------- | :---------------------------------------- | :------------------------------------------- |
| **Managed By**    | Docker (`/var/lib/docker/volumes/`)       | You (any path on your EC2 host)              |
| **Best Use Case** | Databases, stateful production data       | Live code reload, injecting config files     |
| **Portability**   | High (works identically on Linux/Mac/Win) | Tied to host directory structure             |

---

## Step 1: Mount a Local Host Directory into Nginx

1. Navigate to the lab directory:

   ```bash
   cd ~/devops-bootcamp/05-docker/03-storage/lab-02-bind-mounts
   ```

2. Run an Nginx container with `$(pwd)/html` bind-mounted to `/usr/share/nginx/html`:

   ```bash
   docker run -d \
     --name live-web \
     -p 8080:80 \
     -v "\$(pwd)/html":/usr/share/nginx/html \
     nginx:alpine
   ```

3. Verify the page loads via `curl` or your browser (`http://<YOUR-EC2-PUBLIC-IP>:8080`):
   ```bash
   curl http://localhost:8080
   ```

---

## Step 2: Test Live Reload Without Rebuilding

1. Modify `html/index.html` directly on your Ubuntu EC2 host:

   ```bash
   sed -i 's/Version 1.0/Version 2.0 (LIVE UPDATED!)/g' html/index.html
   ```

2. Immediately check the container output again (no `docker build` or `docker restart` needed):
   ```bash
   curl http://localhost:8080
   ```
   > ✅ **Result:** Nginx immediately serves `Version 2.0 (LIVE UPDATED!)` directly from your host directory.

---

## Step 3: Protect Host Files with Read-Only (`:ro`) Mounts

By default, bind mounts are read-write (`rw`), meaning a compromised container could alter or delete files on your EC2 host. Always append `:ro` when a container only needs to read files.

1. Replace `live-web` with a read-only (`:ro`) bind mount:

   ```bash
   docker rm -f live-web

   docker run -d \
     --name readonly-web \
     -p 8080:80 \
     -v "\$(pwd)/html":/usr/share/nginx/html:ro \
     nginx:alpine
   ```

2. Attempt to modify `index.html` from **inside** the container:

   ```bash
   docker exec readonly-web sh -c "echo 'Hacked!' > /usr/share/nginx/html/index.html"
   ```

   > 🔒 **Result:** `sh: can't create /usr/share/nginx/html/index.html: Read-only file system`.

3. Clean up the container:
   ```bash
   docker rm -f readonly-web
   ```

---

## ✅ Module 03 Checkpoint

- You can distinguish when to use **Named Volumes** (databases/state) vs. **Bind Mounts** (local dev/config injection).
- You know how to secure host mounts using `:ro`.
