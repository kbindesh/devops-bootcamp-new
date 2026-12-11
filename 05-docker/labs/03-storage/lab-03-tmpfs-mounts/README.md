# Lab 03: In-Memory Storage with `tmpfs` Mounts (Production Security)

**Module:** `03-storage`  
**Duration:** 15 Minutes  
**Goal:** Configure a Linux `tmpfs` mount to store sensitive runtime data (API tokens, session keys, temporary scratch files) exclusively in the EC2 host's RAM so nothing is ever written to disk or persisted when the container stops.

> 💡 **Linux-Only Feature:** `tmpfs` mounts work only on Linux Docker hosts (like your Ubuntu 24.04 EC2 instance) and are not supported on Docker Desktop for Windows or macOS.

---

## Comparison of All Three Docker Storage Types

| Storage Type      | Where Data Lives                             | Survives Container Removal?     | Production Use Case                                               |
| :---------------- | :------------------------------------------- | :------------------------------ | :---------------------------------------------------------------- |
| **Named Volume**  | Host disk (`/var/lib/docker/volumes/`)       | **Yes**                         | Databases (`PostgreSQL`, `MySQL`), stateful app data              |
| **Bind Mount**    | Specific host disk path (`/home/ubuntu/...`) | **Yes**                         | Config file injection (`nginx.conf`), local dev live reload       |
| **`tmpfs` Mount** | **Host RAM (volatile memory only)**          | **No** (wiped on `docker stop`) | Short-lived secrets, TLS keys, session tokens, fast scratch cache |

---

## Step 1: Launch a Container with a `tmpfs` Mount

Use the `--tmpfs` flag (or `--mount type=tmpfs,...`) to mount an in-memory filesystem inside a container.

1. Run an Alpine container with `/app/secrets` mounted as `tmpfs`:

   ```bash
   docker run -d \
     --name token-service \
     --tmpfs /app/secrets:rw,noexec,nosuid,size=64m \
     alpine sleep 3600
   ```

   - `size=64m` caps RAM usage at 64 MB so a runaway process cannot exhaust your EC2 instance's memory.
   - `noexec,nosuid` hardens security by preventing binaries from being executed out of that directory.

2. Verify inside the container that `/app/secrets` is mounted as `tmpfs` (not `overlay` disk storage):
   ```bash
   docker exec token-service df -h /app/secrets
   ```
   > ✅ **Output:** You will see `Filesystem: tmpfs` with `Size: 64.0M`.

---

## Step 2: Write Sensitive Data & Verify Zero Disk Footprint

1. Simulate an application writing a runtime secret token into `/app/secrets`:

   ```bash
   docker exec token-service sh -c "echo 'SUPER_SECRET_JWT_KEY_98765' > /app/secrets/jwt.key"
   docker exec token-service cat /app/secrets/jwt.key
   ```

2. Inspect the container's mount configuration using `docker inspect`:
   ```bash
   docker inspect -f '{{json .HostConfig.Tmpfs}}' token-service
   ```
   Notice that unlike Named Volumes or Bind Mounts, there is **no host disk path** (`Source`) anywhere on your EC2 EBS volume.

---

## Step 3: Prove Volatile Wipe on Container Stop

Unlike a container's writable `overlay2` layer—where files still exist until `docker rm` is run—a `tmpfs` mount is unmounted and wiped from RAM the instant the container **stops**.

1. Stop (do not remove) the container:

   ```bash
   docker stop token-service
   ```

2. Start the exact same container again and check `/app/secrets`:

   ```bash
   docker start token-service
   docker exec token-service ls -la /app/secrets
   ```

   > 🔒 **Result:** `/app/secrets` is completely empty—`jwt.key` vanished from memory upon stop and never touched your EC2 disk.

3. Clean up the container:
   ```bash
   docker rm -f token-service
   ```

---

## ✅ Module 03 Complete!

You now know how to select the right storage driver for every production workload:

1. **Named Volumes** for persistent databases.
2. **Bind Mounts (`:ro`)** for host configuration files.
3. **`tmpfs` Mounts** for sensitive, high-speed in-memory runtime data.
