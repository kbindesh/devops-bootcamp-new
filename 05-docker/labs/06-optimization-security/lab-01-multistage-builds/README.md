# Lab 01: Multi-Stage Builds & Image Size Optimization (C Edition)

**Module:** `06-optimization-security`  
**Duration:** 30 Minutes  
**Goal:** Dramatically shrink production container images and eliminate attack surface by separating heavy C build toolchains (`gcc`, headers, `make`) from the final runtime image using **multi-stage builds**.

---

## Step 1: Build a Bloated Single-Stage Image

Navigate to the lab directory:

```bash
cd ~/devops-bootcamp/05-docker/06-optimization-security/lab-01-multistage-builds
```

1. Build the single-stage image (`Dockerfile.bloated`), which retains the entire GCC compiler suite, system headers, and C source code inside the final image:

   ```bash
   docker build -f Dockerfile.bloated -t c-api:bloated .
   ```

2. Check its size:
   ```bash
   docker images c-api:bloated
   ```
   > ⚠️ **Notice:** The image is **~1.4 GB** for a 50-line C HTTP server! Shipping compilers and build tools in production wastes registry storage, slows down Kubernetes node pulls, and gives attackers ready-made tools if the container is breached.

---

## Step 2: Build a Multi-Stage Production Image

Inspect `Dockerfile.solution` to see how two `FROM` stages work together:

- **`AS builder`:** Uses `gcc:14` to compile `server.c` with `-static -s` into a standalone, stripped Linux executable (`/app/server`) with zero external shared-library dependencies.
- **Final stage (`FROM alpine:3.20`):** Starts fresh from a ~7 MB Alpine base and uses `COPY --from=builder /app/server .` to pull in **only** the compiled binary—leaving behind all ~1.4 GB of GCC compilers and source files.

1. Build the multi-stage image:

   ```bash
   docker build -f Dockerfile.solution -t c-api:slim .
   ```

2. Compare the sizes of both images side by side:
   ```bash
   docker images c-api
   ```
   > ✅ **Result:** `c-api:slim` is **~8.5 MB**—a **>99% reduction** in image size!

---

## Step 3: Verify Runtime Behavior & Tool Stripping

1. Run the slim image on port `8080`:

   ```bash
   docker run -d --name slim-c-test -p 8080:8080 c-api:slim
   curl http://localhost:8080
   ```

2. Confirm `gcc` does **not** exist inside the production container:

   ```bash
   docker exec slim-c-test which gcc
   ```

   _(Returns empty / non-zero exit code—compilers are completely stripped.)_

3. Clean up:
   ```bash
   docker rm -f slim-c-test
   ```

---

## ✅ Lab Checkpoint

- You reduced a production C service image from **~1.4 GB** down to **~8.5 MB** using `COPY --from=builder` and static linking (`-static`).
- You understand why removing compilers and source code from runtime containers improves deployment speed and security.
