# Lab 01: Probes, Metrics Server, and Resource Pressure

## Lab Details

- **Module**: `06-kubernetes/07-observability-and-logging/lab-01-probes-metrics-server-and-resource-pressure`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system`)
- **Namespace**: `obs-lab`

## Lab Description

This hands-on lab walks through configuring Kubernetes **startup, readiness, and liveness probes**, inspecting real-time CPU and memory consumption through the built-in **K3s Metrics Server** (`kubectl top`), and troubleshooting container resource pressure on a single-node K3s EC2 host. You first deploy healthy probe and CPU-burst workloads, then diagnose and repair a broken deployment experiencing **`OOMKilled` (`Exit Code 137`)**, heavy **CPU throttling**, and a misconfigured **readiness probe**.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/lab-01-probes-metrics-server-and-resource-pressure/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-probed-app.yaml
│   ├── 03-cpu-burst.yaml
│   └── 04-broken-pressure-app.yaml
└── solutions/
    └── pressure-app-fixed.yaml
```

## Lab Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | 1. Check kube-system              |
   |    metrics-server & kubectl top   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 2. Apply manifests/01..03         |
   |    - obs-lab namespace            |
   |    - startup/readiness/liveness   |
   |    - bounded CPU burst pod        |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 3. Apply manifests/04 (BROKEN)    |
   |    pressure-app hits OOMKilled    |
   |    & fails readinessProbe         |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 4. Diagnose & fix pressure-app    |
   |    (compare solutions/)           |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 5. Run ./lab-verify.sh            |
   |    validates broken-lab challenge |
   +-----------------------------------+
```

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (for example, `export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`).
- **Metrics Server**: K3s ships with `metrics-server` enabled by default in `kube-system`. Confirm it is running before starting (do not install a second copy unless you started K3s with `--disable metrics-server`).
- **Tools**: `kubectl`, `bash`, and standard Ubuntu utilities.

## Step 1: Verify K3s Metrics Server

Confirm the `metrics-server` Deployment is ready and serving `metrics.k8s.io`:

```bash
kubectl get deployment metrics-server -n kube-system
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
```

If `kubectl top nodes` returns `Metrics API not available yet`, wait 30–60 seconds after K3s startup and run it again.

## Step 2: Apply Working Probe and CPU Burst Manifests

Apply the namespace, probed web app, and CPU burst workload:

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-probed-app.yaml
kubectl apply -f manifests/03-cpu-burst.yaml
```

Watch the probe lifecycle and live resource usage:

```bash
kubectl get pods -n obs-lab -w
kubectl describe deployment probed-web -n obs-lab
kubectl top pods -n obs-lab --containers
```

Notice how each probe behaves:

- **`startupProbe`**: Shields the container during slow initialization so `livenessProbe` does not restart it prematurely.
- **`readinessProbe`**: Controls whether the Pod IP stays in Service endpoints (`READY 1/1` vs `0/1`) without restarting the container.
- **`livenessProbe`**: Restarts the container when the process hangs or stops answering `/healthz`.

## Step 3: Deploy the Broken Resource-Pressure Lab

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/04-broken-pressure-app.yaml
sleep 15
kubectl get pods -n obs-lab -l app=pressure-app
kubectl describe pod -n obs-lab -l app=pressure-app
```

Inspect why `pressure-app` fails:

1. Its memory limit (`32Mi`) is smaller than the memory buffer it allocates on startup (`64MB`), triggering the Linux kernel OOM killer (`Reason: OOMKilled`, `Exit Code: 137`) and `CrashLoopBackOff`.
2. Its `readinessProbe` checks `/wrong-ready` instead of `/ready`, so even after raising memory it stays `0/1 Ready`.
3. Its CPU limit (`20m`) heavily throttles startup work on the single EC2 node.

## Step 4: Fix the Challenge Deployment

Update Deployment `pressure-app` in namespace `obs-lab` (either with `kubectl edit deployment pressure-app -n obs-lab` or by applying `solutions/pressure-app-fixed.yaml`) so that:

- Memory request is at least `96Mi` and memory limit is at least `192Mi`.
- CPU request is at least `50m` and CPU limit is at least `250m`.
- `readinessProbe` and `livenessProbe` target `/ready` and `/live` on port `8080`.
- All replicas become `1/1 Ready` with `0` restarts on the new ReplicaSet.

```bash
kubectl apply -f solutions/pressure-app-fixed.yaml
kubectl rollout status deployment/pressure-app -n obs-lab
kubectl top pods -n obs-lab -l app=pressure-app
```

## Step 5: Verify the Challenge

Run the challenge-only verification script:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete -f manifests/01-namespace.yaml
```
