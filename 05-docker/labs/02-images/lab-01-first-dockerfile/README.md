# Lab 01: Writing Your First Dockerfile

**Module:** `02-images`  
**Duration:** 30 Minutes  
**Goal:** Containerize a Python Flask API from scratch using core `Dockerfile` instructions (`FROM`, `WORKDIR`, `COPY`, `RUN`, `EXPOSE`, `CMD`), build a tagged image, and test it on your Ubuntu 24.04 EC2 instance.

---

## Step 1: Inspect the Starter Application

Navigate to the lab directory and examine the source files:

```bash
cd ~/devops-bootcamp/05-docker/02-images/lab-01-first-dockerfile
ls -la
```

- `app/app.py` — A lightweight Flask API listening on port `5000` with `/` and `/health` endpoints.
- `app/requirements.txt` — Declares the `Flask` dependency.
- `.dockerignore` — Prevents unnecessary files (like `Dockerfile*` or `.git`) from being sent to the Docker build daemon.
- `Dockerfile` — Starter file with `TODO` placeholders for you to complete.

---

## Step 2: Complete the `Dockerfile`

Open `Dockerfile` in your editor (`nano Dockerfile` or `vim Dockerfile`) and complete the five `TODO` items:

1. **`FROM`**: Use `python:3.12-slim` as the base image.
2. **`WORKDIR`**: Set `/app` as the working directory inside the container.
3. **`COPY` & `RUN`**: Copy `app/requirements.txt` and install dependencies via `pip`.
4. **`COPY`**: Copy `app/app.py` into `/app`.
5. **`CMD`**: Use exec-form JSON syntax `["python", "app.py"]` to launch the server.

> 💡 **Need help?** Compare your work against `Dockerfile.solution` if you get stuck.

---

## Step 3: Build Your Custom Image

Run `docker build` from inside `lab-01-first-dockerfile/`:

```bash
docker build -t flask-ec2-demo:1.0 .
```

Verify your newly built image appears in the local image cache:

```bash
docker images flask-ec2-demo
```

---

## Step 4: Run & Test Your Containerized API

1. Start a container from your custom image, mapping host port `5000` to container port `5000`:

   ```bash
   docker run -d --name api-v1 -p 5000:5000 flask-ec2-demo:1.0
   ```

2. Test both endpoints locally on your EC2 host:

   ```bash
   curl http://localhost:5000/
   curl http://localhost:5000/health
   ```

3. **External Browser Check:** Visit `http://<YOUR-EC2-PUBLIC-IP>:5000/` in your browser. Notice how `container_hostname` matches the short Container ID from `docker ps`!

4. Override the `APP_ENV` environment variable at runtime using `-e`:
   ```bash
   docker rm -f api-v1
   docker run -d --name api-prod -p 5000:5000 -e APP_ENV=production flask-ec2-demo:1.0
   curl http://localhost:5000/
   ```

---

## Step 5: Inspect Image Layers (`docker history`)

Every `FROM`, `RUN`, and `COPY` instruction creates a read-only filesystem layer. Inspect the layers of your image:

```bash
docker history flask-ec2-demo:1.0
```

Clean up your test container before moving to the next lab:

```bash
docker rm -f api-prod
```

---

## ✅ Lab Checkpoint

- You built a working image tagged `flask-ec2-demo:1.0` from a `Dockerfile`.
- You verified `/health` and `/` endpoints over EC2 port `5000`.
- You inspected image layer sizes with `docker history`.
