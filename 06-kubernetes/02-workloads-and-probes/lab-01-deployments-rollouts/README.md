# Module 06: Kubernetes

## Section 02: Workloads and Probes

### Lab 01: Deployments, ReplicaSets, and Rolling Updates

> **Curriculum Path:** `06-kubernetes/02-workloads-and-probes/lab-01-deployments-rollouts`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Create and scale **Deployments** using both imperative (`kubectl create deployment`, `kubectl scale`) and declarative (`kubectl apply`) workflows.
- Understand the hierarchy between **Deployments**, **ReplicaSets**, and **Pods** (including self-healing behavior).
- Perform zero-downtime **Rolling Updates** with custom `maxSurge` and `maxUnavailable` strategies.
- Inspect rollout history, pause/resume rollouts, and execute instant **Rollbacks** (`kubectl rollout undo`).
- Diagnose and recover from a stalled rollout caused by a bad container image.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Section 01 (`01-cluster-setup-and-pods`)**.

---

### 🛠️ Part 1: Imperative-to-Declarative Deployment & Self-Healing

Unlike standalone Pods, a **Deployment** manages a **ReplicaSet**, which continuously ensures the desired number of identical Pod replicas are running and healthy.

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/02-workloads-and-probes/lab-01 && cd ~/k8s-labs/02-workloads-and-probes/lab-01
```

#### 1.2 Bootstrapping a Deployment Manifest

1. **Generate a Deployment YAML manifest using `--dry-run`:**

   ```bash
   kubectl create deployment web-app --image=nginx:1.24-alpine --replicas=3 --port=80 --dry-run=client -o yaml > web-deployment.yaml
   ```

2. **Apply the manifest:**

   ```bash
   kubectl apply -f web-deployment.yaml
   ```

3. **Inspect the Deployment, ReplicaSet, and Pods together:**
   ```bash
   kubectl get deploy,rs,pods -l app=web-app
   ```
   _Checkpoint:_ Observe the naming hierarchy: `deployment.apps/web-app` -> `replicaset.apps/web-app-<hash>` -> `pod/web-app-<hash>-<pod-id>`.

#### 1.3 Testing Self-Healing & Imperative Scaling

1. **Delete one of the Pods to simulate a sudden node/container crash:**

   ```bash
   POD_NAME=\$(kubectl get pods -l app=web-app -o jsonpath='{.items[0].metadata.name}')
   kubectl delete pod \$POD_NAME
   ```

2. **Immediately watch the ReplicaSet replace the terminated Pod:**

   ```bash
   kubectl get pods -l app=web-app
   ```

   _Checkpoint:_ Three Pods are still running (`3/3`), with the replacement Pod showing an age of just a few seconds.

3. **Scale the Deployment imperatively to 5 replicas, then back to 3:**
   ```bash
   kubectl scale deployment web-app --replicas=5
   kubectl get pods -l app=web-app
   kubectl scale deployment web-app --replicas=3
   ```

---

### 🛠️ Part 2: Zero-Downtime Rolling Updates & Rollbacks

When updating an application version, Kubernetes gradually replaces old Pods with new ones using a `RollingUpdate` strategy so traffic is never dropped.

#### 2.1 Triggering a Recorded Rolling Update

1. **Update the container image from `nginx:1.24-alpine` to `nginx:1.25-alpine`:**

   ```bash
   kubectl set image deployment/web-app nginx=nginx:1.25-alpine
   ```

2. **Watch the rollout progress in real time:**

   ```bash
   kubectl rollout status deployment/web-app
   ```

3. **Annotate the revision reason using `kubernetes.io/change-cause`:**

   ```bash
   kubectl annotate deployment/web-app kubernetes.io/change-cause="Upgrade nginx to 1.25-alpine" --overwrite
   ```

4. **Check the rollout history:**

   ```bash
   kubectl rollout history deployment/web-app
   ```

5. **Inspect the active vs. old ReplicaSets:**
   ```bash
   kubectl get rs -l app=web-app
   ```
   _Checkpoint:_ Notice the old ReplicaSet still exists with `DESIRED: 0` and `CURRENT: 0`—this is how Kubernetes enables instant rollbacks!

#### 2.2 Customizing Rollout Strategy (`maxSurge` & `maxUnavailable`)

1. **Create a manifest named `custom-strategy-deploy.yaml`:**

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: api-gateway
     annotations:
       kubernetes.io/change-cause: "Initial v1 deployment with strict rolling update"
   spec:
     replicas: 4
     revisionHistoryLimit: 5
     strategy:
       type: RollingUpdate
       rollingUpdate:
         maxSurge: 1
         maxUnavailable: 0
     selector:
       matchLabels:
         app: api-gateway
     template:
       metadata:
         labels:
           app: api-gateway
           version: v1
       spec:
         containers:
           - name: gateway
             image: nginx:1.25-alpine
             ports:
               - containerPort: 80
   ```

2. **Apply the manifest and verify all 4 replicas are Ready:**
   ```bash
   kubectl apply -f custom-strategy-deploy.yaml
   kubectl rollout status deployment/api-gateway
   ```
   _Note:_ With `maxSurge: 1` and `maxUnavailable: 0`, Kubernetes guarantees at least 4 Pods are always serving traffic while spinning up at most 1 extra Pod (5 total) during an upgrade.

---

### 🚨 Part 3: Troubleshooting a Broken Rollout & Executing a Rollback

Simulate a bad CI/CD deployment where a developer pushes a non-existent image tag to `web-app`.

1. **Trigger a broken rollout:**

   ```bash
   kubectl set image deployment/web-app nginx=nginx:99.99-broken
   kubectl annotate deployment/web-app kubernetes.io/change-cause="Deploy broken v99.99 release" --overwrite
   ```

2. **Observe the stalled rollout:**

   ```bash
   kubectl get pods -l app=web-app
   kubectl get rs -l app=web-app
   ```

   _Checkpoint:_ Notice that `RollingUpdate` automatically halts the rollout once the new ReplicaSet fails with `ImagePullBackOff`, keeping your existing `1.25-alpine` Pods alive so production stays online!

3. **Your Debugging & Recovery Tasks:**
   - **Task A:** Inspect `kubectl rollout history deployment/web-app` to identify the broken revision number and the last healthy revision number.
   - **Task B:** Roll back `web-app` to the previous healthy revision (`nginx:1.25-alpine`):
     ```bash
     kubectl rollout undo deployment/web-app
     ```
   - **Task C:** Verify the rollback completed cleanly and the broken Pod is terminated:
     ```bash
     kubectl rollout status deployment/web-app
     kubectl get pods -l app=web-app
     ```

---

### 🧪 Part 4: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 5: Cleanup

Delete both Deployments (which automatically cascades and deletes their ReplicaSets and Pods):

```bash
kubectl delete deployment web-app api-gateway
```

---

### ✅ Lab Verification Checklist

- [ ] Bootstrapped `web-deployment.yaml` via `--dry-run=client -o yaml` and verified ReplicaSet self-healing.
- [ ] Scaled a Deployment imperatively using `kubectl scale`.
- [ ] Executed a zero-downtime rolling update and tracked revisions with `kubectl rollout history`.
- [ ] Configured `maxSurge: 1` and `maxUnavailable: 0` in `custom-strategy-deploy.yaml`.
- [ ] Recovered from a broken image rollout using `kubectl rollout undo`.
