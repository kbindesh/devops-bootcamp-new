# Lab 01: Setting Up a Lightweight Kubernetes Cluster with K3s on Ubuntu 24.04

> **Module:** `06-kubernetes`  
> **Topic:** `01-cluster-setup-and-pods`  
> **Estimated Time:** 30–45 minutes  
> **Difficulty:** Beginner

## Overview

In this lab, you will provision a single-node Kubernetes cluster using **K3s** on **Ubuntu 24.04 LTS**, configure `kubectl` access for a non-root user, inspect core cluster components, and deploy your first Pod using both imperative commands and declarative YAML manifests.

## Prerequisites

- A fresh **Ubuntu 24.04 LTS** machine (VM, cloud instance, or WSL2) with at least:
  - **2 vCPUs**
  - **2 GB RAM**
  - **20 GB Disk Space**
- SSH or terminal access with `sudo` privileges
- Basic familiarity with Linux commands and YAML syntax

## Learning Objectives

By the end of this lab, you will be able to:

- [ ] Prepare an Ubuntu 24.04 host for Kubernetes (packages and firewall rules)
- [ ] Install and verify a single-node K3s cluster
- [ ] Configure `kubectl` to run without `sudo`
- [ ] Inspect cluster nodes and system pods in the `kube-system` namespace
- [ ] Deploy, inspect, and clean up Pods using imperative commands and declarative manifests

---

## Lab Instructions

### Step 1: Prepare the Ubuntu 24.04 Environment

Update the package index and install essential utilities (`curl` is required for the K3s installation script).

```bash
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y curl vim jq
```

_(Optional)_ If UFW (Uncomplicated Firewall) is active on your Ubuntu host, allow the Kubernetes API server port (`6443`) and pod/service CIDR ranges:

```bash
sudo ufw status

# Run the following commands ONLY if UFW status is "active":
sudo ufw allow 6443/tcp
sudo ufw allow from 10.42.0.0/16 to any
sudo ufw allow from 10.43.0.0/16 to any
```

---

### Step 2: Install K3s (Server / Control Plane)

Run the official K3s installation script. Passing `--write-kubeconfig-mode 644` ensures non-root users can read the generated `kubeconfig` file.

```bash
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644" sh -
```

Verify that the K3s systemd service is active and running:

```bash
sudo systemctl status k3s --no-pager
```

> **Expected Output:** Look for `Active: active (running)` in the service status output.

---

### Step 3: Configure `kubectl` for Your User

K3s bundles `kubectl` and writes cluster credentials to `/etc/rancher/k3s/k3s.yaml`. Copy this file to your user's home directory so you can run standard `kubectl` commands without `sudo`.

```bash
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $(id -u):$(id -g) ~/.kube/config
chmod 600 ~/.kube/config
```

Export `KUBECONFIG` in your `.bashrc` so it persists across terminal sessions:

```bash
echo 'export KUBECONFIG=~/.kube/config' >> ~/.bashrc
source ~/.bashrc
```

---

### Step 4: Verify Cluster Health & System Components

1. **Check Node Status:**

   ```bash
   kubectl get nodes -o wide
   ```

   Wait until the `STATUS` column shows **`Ready`**. Take note of the Kubernetes version, internal IP, and container runtime (`containerd`).

2. **Inspect Control Plane & System Pods:**

   ```bash
   kubectl get pods -n kube-system
   ```

   Observe the core components K3s deploys automatically:
   - `coredns` — Cluster DNS resolution
   - `local-path-provisioner` — Dynamic local volume provisioning
   - `metrics-server` — Container resource metrics
   - `traefik` — Default Ingress controller

---

### Step 5: Deploy and Inspect Your First Pod

Navigate to this lab's directory (or create a working directory and copy the files from [`./manifests/`](./manifests/)).

#### Part A: Imperative Pod Creation

Create a quick Pod directly via the CLI using `kubectl run`:

```bash
kubectl run web-imperative --image=nginx:1.27-alpine --port=80
kubectl get pods -w
```

_(Press `Ctrl + C` once the status transitions from `ContainerCreating` to `Running`.)_

#### Part B: Declarative Pod Creation (Best Practice)

Review [`manifests/nginx-pod.yaml`](./manifests/nginx-pod.yaml) and apply it to your cluster:

```bash
kubectl apply -f manifests/nginx-pod.yaml
```

#### Part C: Inspect & Interact with the Pod

1. **Check Pod IP and Node assignment:**

   ```bash
   kubectl get pods -o wide
   ```

2. **View detailed Pod events and configuration:**

   ```bash
   kubectl describe pod web-declarative
   ```

3. **Verify Nginx is serving HTTP traffic via port-forwarding:**

   ```bash
   kubectl port-forward pod/web-declarative 8080:80 &
   curl -I http://localhost:8080
   ```

   > **Expected Output:** `HTTP/1.1 200 OK`

4. **Stop the background port-forward process and view Pod logs:**

   ```bash
   kill %1
   kubectl logs web-declarative
   ```

---

### Step 6: Clean Up Lab Resources

Remove the test Pods created during this lab while leaving the K3s cluster intact for future labs:

```bash
kubectl delete pod web-imperative
kubectl delete -f manifests/nginx-pod.yaml
kubectl get pods
```

> **Note:** If you ever need to completely uninstall K3s from your Ubuntu machine, run `/usr/local/bin/k3s-uninstall.sh`.

---

## Knowledge Check & Validation Challenge

Complete these tasks on your own to confirm mastery before moving to the next lab:

1. Run `kubectl get pods -A` and identify which namespace hosts the `traefik` controller pod.
2. Deploy [`manifests/redis-challenge.yaml`](./manifests/redis-challenge.yaml) (or write your own manifest) to create a Pod named `redis-cache` running `redis:7-alpine`.
3. Execute `redis-cli ping` inside the running container using `kubectl exec` and verify that it returns `PONG`:

   ```bash
   kubectl exec -it redis-cache -- redis-cli ping
   ```

4. Clean up the `redis-cache` Pod once verified.
