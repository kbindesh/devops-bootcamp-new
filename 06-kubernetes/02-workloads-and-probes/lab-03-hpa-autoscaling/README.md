# Module 06: Kubernetes

## Section 02: Workloads and Probes

### Lab 03: Horizontal Pod Autoscaling (HPA) & Metrics Server

> **Curriculum Path:** `06-kubernetes/02-workloads-and-probes/lab-03-hpa-autoscaling`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Verify **Metrics Server** availability and query live node/pod CPU and memory consumption using `kubectl top`.
- Create a **HorizontalPodAutoscaler (HPA)** using both imperative (`kubectl autoscale`) and declarative (`autoscaling/v2`) workflows.
- Generate live HTTP load against a Service to trigger automatic Pod scale-out and observe scale-in cooldown behavior.
- Diagnose and fix an HPA stuck in `<unknown>` target status caused by missing container resource requests.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Lab 02 (`lab-02-health-probes`)**.

---

### 🛠️ Part 1: Verifying Metrics Server & Live Resource Usage

The Horizontal Pod Autoscaler relies on the Kubernetes **Metrics Server** to scrape real-time CPU and memory utilization from every node's `kubelet`. _(Note: K3s bundles `metrics-server` automatically out of the box!)_

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/02-workloads-and-probes/lab-03 && cd ~/k8s-labs/02-workloads-and-probes/lab-03
```

#### 1.2 Inspecting Live Cluster Metrics

1. **Confirm the `metrics-server` Pod is running in `kube-system`:**

   ```bash
   kubectl get pods -n kube-system -l k8s-app=metrics-server
   ```

2. **Query real-time CPU and memory utilization across nodes and Pods:**
   ```bash
   kubectl top nodes
   kubectl top pods -A
   ```
   _Checkpoint:_ If `kubectl top nodes` returns CPU cores and memory bytes without errors, your metrics pipeline is healthy and ready for HPA.

---

### 🛠️ Part 2: Deploying an Application & Creating an HPA

For HPA to calculate CPU utilization percentages (`current CPU / requested CPU`), **every container in the target Deployment must define `resources.requests.cpu`**.

#### 2.1 Deploy a CPU-Bound Web Application

1. **Create `php-apache.yaml`:**
   This lightweight PHP/Apache image executes a math loop on every HTTP request to simulate real CPU load.

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: php-apache
   spec:
     replicas: 1
     selector:
       matchLabels:
         app: php-apache
     template:
       metadata:
         labels:
           app: php-apache
       spec:
         containers:
           - name: php-apache
             image: registry.k8s.io/hpa-example
             ports:
               - containerPort: 80
             resources:
               requests:
                 cpu: "200m"
                 memory: "128Mi"
               limits:
                 cpu: "500m"
                 memory: "256Mi"
   ---
   apiVersion: v1
   kind: Service
   metadata:
     name: php-apache
   spec:
     selector:
       app: php-apache
     ports:
       - port: 80
         targetPort: 80
   ```

2. **Apply the manifest and wait for the Pod to become Ready:**
   ```bash
   kubectl apply -f php-apache.yaml
   kubectl rollout status deployment/php-apache
   ```

#### 2.2 Imperative-to-Declarative HPA Creation

1. **Generate an HPA manifest using `kubectl autoscale` with `--dry-run`:**
   Target **50% average CPU utilization**, scaling between **1 and 5 replicas**:

   ```bash
   kubectl autoscale deployment php-apache --cpu-percent=50 --min=1 --max=5 --dry-run=client -o yaml > php-apache-hpa.yaml
   ```

2. **Apply the HPA manifest:**

   ```bash
   kubectl apply -f php-apache-hpa.yaml
   ```

3. **Inspect the HPA status (wait ~15–30 seconds for initial metrics collection):**
   ```bash
   kubectl get hpa php-apache
   ```
   _Checkpoint:_ Confirm `TARGETS` changes from `<unknown>/50%` to `0%/50%` (or `1%/50%`).

---

### 🛠️ Part 3: Load Testing & Observing Scale-Out / Scale-In

1. **Launch a temporary load-generator Pod in a separate terminal (or background) to flood `http://php-apache` with requests:**

   ```bash
   kubectl run load-generator --image=busybox:1.36 --restart=Never -- /bin/sh -c "while true; do wget -q -O- http://php-apache; done"
   ```

2. **Watch the HPA scale out the Deployment as CPU spikes past 50%:**

   ```bash
   kubectl get hpa php-apache -w
   ```

   _(Wait 1–2 minutes until `TARGETS` exceeds `50%` and `REPLICAS` scales up from `1` toward `5`. Press `Ctrl+C` once you see `REPLICAS >= 3`.)_

3. **Verify the new Pods are running and check `kubectl top pods`:**

   ```bash
   kubectl get pods -l app=php-apache
   kubectl top pods -l app=php-apache
   ```

4. **Stop the load generator to observe scale-in behavior:**
   ```bash
   kubectl delete pod load-generator
   ```
   _(Note: By default, Kubernetes waits **5 minutes**—the stabilization window—before scaling Pods back down to `1` to prevent flapping.)_

---

### 🚨 Part 4: Troubleshooting a Broken HPA (`<unknown>` Target)

Create a file named `broken-hpa.yaml` containing a Deployment and an `autoscaling/v2` HPA that fails to read CPU metrics:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: legacy-worker
spec:
  replicas: 1
  selector:
    matchLabels:
      app: legacy-worker
  template:
    metadata:
      labels:
        app: legacy-worker
    spec:
      containers:
        - name: worker
          image: nginx:1.25-alpine
---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: legacy-worker-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: legacy-worker
  minReplicas: 1
  maxReplicas: 4
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 60
```

1. **Deploy the broken resources:**

   ```bash
   kubectl apply -f broken-hpa.yaml
   ```

2. **Wait ~15 seconds and inspect the HPA:**

   ```bash
   kubectl get hpa legacy-worker-hpa
   kubectl describe hpa legacy-worker-hpa
   ```

   _Checkpoint:_ Notice `TARGETS` is stuck at `<unknown>/60%` and `kubectl describe` reports `FailedGetResourceMetric: missing request for cpu`.

3. **Your Debugging Task:**
   - Update `broken-hpa.yaml` to add `resources.requests.cpu: "100m"` and `resources.requests.memory: "128Mi"` to the `worker` container inside `legacy-worker`.
   - Re-apply `broken-hpa.yaml` and wait ~20 seconds until `kubectl get hpa legacy-worker-hpa` reports a numeric CPU percentage (e.g., `0%/60%`) instead of `<unknown>/60%`.

---

### 🧪 Part 5: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 6: Cleanup

Remove all resources created during this lab:

```bash
kubectl delete hpa php-apache legacy-worker-hpa
kubectl delete deployment php-apache legacy-worker
kubectl delete service php-apache
```

---

### ✅ Lab Verification Checklist

- [ ] Verified Metrics Server health using `kubectl top nodes` and `kubectl top pods`.
- [ ] Bootstrapped `php-apache-hpa.yaml` imperatively with `--dry-run=client -o yaml`.
- [ ] Generated live HTTP load and watched HPA automatically scale `php-apache` replicas out.
- [ ] Diagnosed and resolved `<unknown>` metric status on `legacy-worker-hpa` by adding CPU resource requests.
