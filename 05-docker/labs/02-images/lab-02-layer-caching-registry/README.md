# Lab 02: Layer Caching & Pushing Images to Docker Hub

**Module:** `02-images`  
**Duration:** 30 Minutes  
**Goal:** Understand how Docker's build cache works by benchmarking an unoptimized vs. cache-optimized `Dockerfile`, re-tagging images, and pushing your custom image to Docker Hub.

---

## Step 1: Benchmark an Unoptimized `Dockerfile`

Navigate to the lab directory:

```bash
cd ~/devops-bootcamp/05-docker/02-images/lab-02-layer-caching-registry
```

1. Build the unoptimized image using `-f Dockerfile.unoptimized`:

   ```bash
   docker build -f Dockerfile.unoptimized -t cache-demo:bad .
   ```

2. Simulate a minor application code change by appending a comment to `app/app.py`:

   ```bash
   echo "# minor code change" >> app/app.py
   ```

3. Rebuild the image and observe the build output:
   ```bash
   docker build -f Dockerfile.unoptimized -t cache-demo:bad .
   ```
   > ⚠️ **Notice:** Even though `requirements.txt` did not change, `COPY app/ .` invalidated the cache, forcing `RUN pip install` to re-download and reinstall all Python packages from scratch!

---

## Step 2: Benchmark a Cache-Optimized `Dockerfile`

1. Build the optimized image (`Dockerfile.cached`), which copies `requirements.txt` _before_ copying `app.py`:

   ```bash
   docker build -f Dockerfile.cached -t cache-demo:good .
   ```

2. Make another code change to `app/app.py`:

   ```bash
   echo "# second code change" >> app/app.py
   ```

3. Rebuild `cache-demo:good`:
   ```bash
   docker build -f Dockerfile.cached -t cache-demo:good .
   ```
   > ✅ **Notice:** Docker reports **`CACHED`** on both `COPY app/requirements.txt .` and `RUN pip install ...`, completing the rebuild in under 1 second!

---

## Step 3: Tag & Push Your Image to Docker Hub

To share images with teammates or deploy them to a Kubernetes cluster later in this bootcamp, push them to a container registry like Docker Hub.

> 💡 _Don't have a Docker Hub account?_ You can create a free account at [https://docker.com](https://docker.com) or skip Step 3 and practice local tagging with `docker tag`.

1. Log in to Docker Hub from your EC2 terminal (use a Personal Access Token or password):

   ```bash
   docker login
   ```

2. Tag your local image using the required `<dockerhub-username>/<repo>:<tag>` format (replace `<YOUR-DOCKERHUB-USER>` with your actual username):

   ```bash
   docker tag cache-demo:good <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:1.0
   docker tag cache-demo:good <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:latest
   ```

3. Verify the new tags share the exact same **Image ID** as `cache-demo:good`:

   ```bash
   docker images | grep flask-bootcamp-demo
   ```

4. Push both tags to Docker Hub:

   ```bash
   docker push <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:1.0
   docker push <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:latest
   ```

5. **Verify Pull from Registry:** Remove your local copy and pull it fresh from Docker Hub:
   ```bash
   docker rmi <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:1.0
   docker pull <YOUR-DOCKERHUB-USER>/flask-bootcamp-demo:1.0
   ```

---

## ✅ Module 02 Checkpoint

- You know why ordering `Dockerfile` instructions from least-frequently changed to most-frequently changed speeds up CI/CD builds.
- You can tag images (`docker tag`) and push/pull them from a remote container registry.
