# Module 06: Kubernetes

## Section 02: Workloads and Probes

### Lab 02: Liveness, Readiness, and Startup Probes

> **Curriculum Path:** `06-kubernetes/02-workloads-and-probes/lab-02-health-probes`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Configure **Liveness Probes** (`exec`, `httpGet`, `tcpSocket`) to automatically detect and restart deadlocked containers.
- Configure **Readiness Probes** to prevent Kubernetes Services from routing user traffic to Pods that are not yet ready.
- Implement **Startup Probes** to protect slow-initializing legacy or heavy applications from premature Liveness restarts.
- Diagnose and resolve probe-induced `CrashLoopBackOff` and `0/1 Ready` states using `kubectl describe` and `kubectl get events`.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Lab 01 (`lab-01-deployments-rollouts`)**.

---

### 🛠️ Part 1: Liveness Probes (Detecting & Restarting Deadlocks)

A **Liveness Probe** answers the question: _"Is the container still alive and healthy?"_ If a Liveness probe fails repeatedly, the `kubelet` kills the container and restarts it according to the Pod's `restartPolicy`.

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/02-workloads-and-probes/lab-02 && cd ~/k8s-labs/02-workloads-and-probes/lab-02
```

#### 1.2 Simulating an Application Deadlock with an `exec` Liveness Probe

1. **Create a manifest named `liveness-exec.yaml`:**
   This container creates `/tmp/healthy` on startup, deletes it after 20 seconds to simulate an internal deadlock, and checks for that file every 5 seconds.

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: liveness-demo
     labels:
       app: probe-demo
   spec:
     containers:
       - name: worker
         image: busybox:1.36
         command:
           - /bin/sh
           - -c
           - touch /tmp/healthy; sleep 20; rm -f /tmp/healthy; sleep 600
         livenessProbe:
           exec:
             command:
               - cat
               - /tmp/healthy
           initialDelaySeconds: 5
           periodSeconds: 5
           failureThreshold: 2
   ```

2. **Deploy the Pod and watch its restart behavior (~35–45 seconds):**

   ```bash
   kubectl apply -f liveness-exec.yaml
   kubectl get pod liveness-demo -w
   ```

   _(Press `Ctrl+C` once you observe `RESTARTS` increment from `0` to `1`.)_

3. **Inspect the Liveness failure events:**
   ```bash
   kubectl describe pod liveness-demo | grep -A 10 "Events:"
   ```
   _Checkpoint:_ Confirm you see `Warning Unhealthy: Liveness probe failed: cat: can't open '/tmp/healthy': No such file or directory` followed by `Killing` and container restart.

---

### 🛠️ Part 2: Readiness Probes (Controlling Traffic Routing)

A **Readiness Probe** answers the question: _"Is the container ready to accept traffic?"_ Unlike Liveness probes, a failing Readiness probe does **not** restart the container—instead, it marks the Pod `0/1 Ready` and removes its IP from any matching Service endpoints until the probe passes.

#### 2.1 Deploying a Deployment & Service with an `httpGet` Readiness Probe

1. **Create `readiness-deploy.yaml`:**

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: web-readiness
   spec:
     replicas: 2
     selector:
       matchLabels:
         app: web-readiness
     template:
       metadata:
         labels:
           app: web-readiness
       spec:
         containers:
           - name: nginx
             image: nginx:1.25-alpine
             ports:
               - containerPort: 80
             readinessProbe:
               httpGet:
                 path: /healthz.html
                 port: 80
               initialDelaySeconds: 3
               periodSeconds: 5
   ---
   apiVersion: v1
   kind: Service
   metadata:
     name: web-readiness-svc
   spec:
     selector:
       app: web-readiness
     ports:
       - port: 80
         targetPort: 80
   ```

2. **Apply the manifest:**

   ```bash
   kubectl apply -f readiness-deploy.yaml
   ```

3. **Check Pod readiness and Service endpoints:**

   ```bash
   kubectl get pods -l app=web-readiness
   kubectl get endpoints web-readiness-svc
   ```

   _Checkpoint:_ Both Pods are `Running`, yet `READY` shows `0/1` and `ENDPOINTS` shows `<none>` because `/usr/share/nginx/html/healthz.html` does not exist yet!

4. **Simulate the application finishing its warmup by creating `/healthz.html` inside both Pods:**

   ```bash
   for pod in \$(kubectl get pods -l app=web-readiness -o jsonpath='{.items[*].metadata.name}'); do
     kubectl exec "\$pod" -- /bin/sh -c "echo OK > /usr/share/nginx/html/healthz.html"
   done
   ```

5. **Verify Pods become `1/1 Ready` and populate Service endpoints:**
   ```bash
   sleep 6
   kubectl get pods -l app=web-readiness
   kubectl get endpoints web-readiness-svc
   ```

---

### 🛠️ Part 3: Startup Probes (Protecting Slow-Starting Apps)

If an application takes 45 seconds to boot (e.g., loading ML models or warming JVM caches), a Liveness probe with `initialDelaySeconds: 10` and `failureThreshold: 3` will kill the container at 25 seconds—trapping it in an infinite `CrashLoopBackOff`. A **Startup Probe** disables Liveness and Readiness checks until the application finishes booting.

1. **Create `startup-probe-pod.yaml`:**
   This Pod simulates a 25-second initialization phase before Nginx starts serving on port `80` (`tcpSocket`).

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: slow-boot-app
   spec:
     containers:
       - name: app
         image: nginx:1.25-alpine
         command:
           - /bin/sh
           - -c
           - "echo 'Initializing heavy caches (25s)...'; sleep 25; exec nginx -g 'daemon off;'"
         ports:
           - containerPort: 80
         startupProbe:
           tcpSocket:
             port: 80
           periodSeconds: 5
           failureThreshold: 10
         livenessProbe:
           httpGet:
             path: /
             port: 80
           periodSeconds: 5
           failureThreshold: 2
   ```

   _(Math check: `periodSeconds (5s) _ failureThreshold (10) = 50s` maximum startup window—plenty of headroom for the 25s boot time!)\*

2. **Apply and watch the Pod transition smoothly to `1/1 Running` with `0` restarts:**
   ```bash
   kubectl apply -f startup-probe-pod.yaml
   kubectl get pod slow-boot-app -w
   ```
   _(Press `Ctrl+C` once `READY` becomes `1/1`.)_

---

### 🚨 Part 4: Troubleshooting Misconfigured Probes

Create a file named `broken-probes.yaml` containing two broken workloads:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: broken-liveness-port
spec:
  containers:
    - name: web
      image: nginx:1.25-alpine
      ports:
        - containerPort: 80
      livenessProbe:
        httpGet:
          path: /
          port: 8080
        initialDelaySeconds: 3
        periodSeconds: 3
        failureThreshold: 2
---
apiVersion: v1
kind: Pod
metadata:
  name: broken-startup-timeout
spec:
  containers:
    - name: legacy-api
      image: nginx:1.25-alpine
      command:
        - /bin/sh
        - -c
        - "sleep 20; exec nginx -g 'daemon off;'"
      ports:
        - containerPort: 80
      startupProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 5
        failureThreshold: 2
```

1. **Deploy the broken Pods:**

   ```bash
   kubectl apply -f broken-probes.yaml
   ```

2. **Wait ~15–20 seconds and inspect their states:**

   ```bash
   kubectl get pods broken-liveness-port broken-startup-timeout
   ```

3. **Your Debugging Tasks:**
   - **Task A (`broken-liveness-port`):** Use `kubectl describe pod broken-liveness-port` to find why the Liveness probe is failing and restarting the container. Fix the probe port to `80` and replace the Pod (`kubectl replace --force -f broken-probes.yaml`).
   - **Task B (`broken-startup-timeout`):** Calculate why `startupProbe` is killing `legacy-api` before its 20-second boot completes (`5s * 2 = 10s < 20s`). Increase `failureThreshold` to `8` (40s window), update `broken-probes.yaml`, and force-replace the Pod until both Pods show `1/1 Running` with `0` restarts.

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
kubectl delete pod liveness-demo slow-boot-app broken-liveness-port broken-startup-timeout
kubectl delete deployment web-readiness
kubectl delete service web-readiness-svc
```

---

### ✅ Lab Verification Checklist

- [ ] Observed automatic container restart triggered by an `exec` Liveness probe failure.
- [ ] Verified how a Readiness probe controls Service `Endpoints` without restarting the container.
- [ ] Protected a slow-booting container from `CrashLoopBackOff` using a `tcpSocket` Startup probe.
- [ ] Diagnosed and fixed both a wrong probe port and an under-provisioned `startupProbe` `failureThreshold`.
