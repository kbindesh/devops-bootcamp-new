# Lab 03: `host` and `none` Network Drivers

**Module:** `04-networking`  
**Duration:** 15 Minutes  
**Goal:** Explore Docker's built-in `host` network driver (removing network namespace isolation for direct EC2 host networking) and `none` network driver (complete network air-gapping for batch jobs and security-critical tasks).

> 💡 **Linux-Only Behavior:** Like `tmpfs`, `--network host` binds directly to the Linux host's network interfaces (`eth0`/`ens5` on your Ubuntu 24.04 EC2 VM).

---

## Comparison of Built-In Docker Network Drivers

| Network Driver                  | Isolation Level                             | Port Mapping (`-p`) Needed? | Best Production Use Case                                                          |
| :------------------------------ | :------------------------------------------ | :-------------------------- | :-------------------------------------------------------------------------------- |
| **`bridge`** (default / custom) | Isolated virtual subnet + NAT               | **Yes** (`-p 8080:80`)      | Standard microservices, multi-container apps                                      |
| **`host`**                      | **None** (shares EC2 host's network stack)  | **No** (ignored by Docker)  | High-throughput monitoring agents (Prometheus Node Exporter), low-latency proxies |
| **`none`**                      | **Complete** (loopback `lo` interface only) | **No** (no external access) | Offline batch processing, data sanitization, untrusted code execution             |

---

## Part 1: Using the `host` Network Driver (`--network host`)

With `--network host`, the container does **not** get its own IP address. Instead, any port the container listens on opens **directly** on your EC2 instance's network interface.

1. Run an Nginx container using `--network host` (notice we omit `-p 80:80`):

   ```bash
   docker run -d --name host-nginx --network host nginx:alpine
   ```

2. Verify that port `80` is now listening directly on your Ubuntu EC2 host:

   ```bash
   ss -tulnp | grep :80
   curl -I http://localhost:80
   ```

3. Inspect the container's network settings—notice `IPAddress` is completely empty because it shares the EC2 host's IP:

   ```bash
   docker inspect -f '{{json .NetworkSettings.Networks.host}}' host-nginx
   ```

4. **Demonstrate Port Conflict Trade-Off:** Try starting a second Nginx container on `--network host`:

   ```bash
   docker run --rm --network host nginx:alpine
   ```

   > ⚠️ **Result:** Nginx crashes immediately with `bind() to 0.0.0.0:80 failed (98: Address already in use)` because host-mode containers cannot remap ports (`-p` is ignored).

5. Clean up `host-nginx`:
   ```bash
   docker rm -f host-nginx
   ```

---

## Part 2: Complete Air-Gap Isolation with the `none` Driver (`--network none`)

The `none` driver disables all external networking for a container, leaving only the local loopback interface (`127.0.0.1`).

1. Launch an Alpine container attached to the `none` network:

   ```bash
   docker run -d --name airgapped-worker --network none alpine sleep 3600
   ```

2. Check the network interfaces inside `airgapped-worker` (you will see only `lo`, with no `eth0`):

   ```bash
   docker exec airgapped-worker ip addr
   ```

3. Attempt to reach the internet or resolve DNS from inside the container:

   ```bash
   docker exec airgapped-worker ping -c 2 8.8.8.8
   ```

   > 🔒 **Security Verified:** `ping: sendto: Network unreachable`. No outbound data exfiltration or inbound network attacks are possible.

4. Clean up `airgapped-worker`:
   ```bash
   docker rm -f airgapped-worker
   ```

---

## ✅ Module 04 Complete!

You have now practiced all three core Linux Docker network modes:

1. **User-Defined `bridge`:** Default choice for multi-container apps with automatic DNS and tier isolation.
2. **`host`:** Zero-NAT performance when a container needs direct access to EC2 host interfaces.
3. **`none`:** Maximum network isolation for offline workloads.
