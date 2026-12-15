# Module 06: Kubernetes

## Section 01: Cluster Setup and Pods

### Lab 03: Namespaces, ResourceQuotas, and LimitRanges

> **Curriculum Path:** `06-kubernetes/01-cluster-setup-and-pods/lab-03-namespaces-and-quotas`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Create, inspect, and switch between Kubernetes **Namespaces** using both imperative and declarative workflows.
- Understand cross-namespace DNS resolution (`<service>.<namespace>.svc.cluster.local`).
- Enforce namespace-wide compute and object boundaries using **ResourceQuotas**.
- Automate default container CPU/memory requests and limits using **LimitRanges**.
- Diagnose and resolve API admission rejections (`Forbidden: exceeded quota` and `LimitRange` violations) when scheduling Pods.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (Minikube, Kind, Docker Desktop, or a managed cloud cluster).
- `kubectl` installed and configured to communicate with your cluster.
- Completion of **Lab 02 (`lab-02-pods-and-debugging`)**—familiarity with Pods, YAML manifests, and `--dry-run`.

---

### 🛠️ Part 1: Working with Namespaces (Imperative & Declarative)

Namespaces provide logical isolation for teams, environments (`dev`, `staging`, `prod`), or workloads sharing a single Kubernetes cluster.

#### 1.1 Workspace Setup

Create a dedicated working directory for this lab:

```bash
mkdir -p ~/k8s-labs/01-cluster-setup-and-pods/lab-03 && cd ~/k8s-labs/01-cluster-setup-and-pods/lab-03
```

#### 1.2 Inspecting Default Namespaces

1. **List existing namespaces in your cluster:**

   ```bash
   kubectl get namespaces
   ```

   _(Shorthand: `kubectl get ns`)_

2. **View control-plane and system Pods running inside `kube-system`:**
   ```bash
   kubectl get pods -n kube-system
   ```

#### 1.3 Creating Namespaces (Imperative-to-Declarative)

1. **Create the `team-alpha` namespace imperatively:**

   ```bash
   kubectl create namespace team-alpha
   ```

2. **Bootstrap a YAML manifest for `team-beta` using `--dry-run`:**

   ```bash
   kubectl create namespace team-beta --dry-run=client -o yaml > team-beta-ns.yaml
   ```

   Open `team-beta-ns.yaml` and add an environment label (`env: staging`):

   ```yaml
   apiVersion: v1
   kind: Namespace
   metadata:
     name: team-beta
     labels:
       env: staging
   ```

   Apply the declarative manifest:

   ```bash
   kubectl apply -f team-beta-ns.yaml
   ```

3. **Verify both namespaces and their labels:**
   ```bash
   kubectl get ns --show-labels
   ```

#### 1.4 Switching Your Active Context Namespace

Avoid typing `-n team-alpha` on every command by setting `team-alpha` as the default namespace in your current `kubeconfig` context:

```bash
kubectl config set-context --current --namespace=team-alpha
```

Verify your active context namespace:

```bash
kubectl config view --minify | grep namespace:
```

_(Note: Any `kubectl` command run without `-n` will now target `team-alpha` automatically.)_

---

### 🛠️ Part 2: Enforcing Boundaries with ResourceQuota

In shared multi-tenant clusters, one team accidentally deploying unthrottled Pods can exhaust node CPU and memory for everyone else. A **ResourceQuota** caps aggregate compute (CPU/Memory) and API object counts (Pods, Services, ConfigMaps) per namespace.

#### 2.1 Create a ResourceQuota Manifest

Create a file named `alpha-quota.yaml`:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: alpha-compute-quota
  namespace: team-alpha
spec:
  hard:
    pods: "3"
    requests.cpu: "500m"
    requests.memory: "512Mi"
    limits.cpu: "1"
    limits.memory: "1Gi"
```

1. **Apply the quota:**

   ```bash
   kubectl apply -f alpha-quota.yaml
   ```

2. **Inspect the quota status:**
   ```bash
   kubectl describe resourcequota alpha-compute-quota -n team-alpha
   ```
   _Checkpoint:_ Confirm the `Used` column shows `0` across all tracked resources.

#### 2.2 Observe Quota Admission Enforcement

Once a CPU/Memory `ResourceQuota` is active in a namespace, **every Pod created in that namespace must specify resource requests and limits**—otherwise the Kubernetes API server rejects the Pod immediately.

1. **Attempt to deploy an unbounded Pod imperatively:**

   ```bash
   kubectl run test-unbounded --image=nginx:1.25-alpine -n team-alpha
   ```

   _Expected Error:_

   ```text
   Error from server (Forbidden): pods "test-unbounded" is forbidden: failed quota: alpha-compute-quota: must specify limits.cpu,limits.memory,requests.cpu,requests.memory
   ```

2. **Deploy a compliant Pod WITH explicit requests and limits:**
   Create `compliant-pod.yaml`:
   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: alpha-web
     namespace: team-alpha
   spec:
     containers:
       - name: nginx
         image: nginx:1.25-alpine
         resources:
           requests:
             cpu: "200m"
             memory: "256Mi"
           limits:
             cpu: "400m"
             memory: "512Mi"
   ```
   Apply and inspect the updated quota consumption:
   ```bash
   kubectl apply -f compliant-pod.yaml
   kubectl describe resourcequota alpha-compute-quota -n team-alpha
   ```
   _Checkpoint:_ Notice `Used` now displays `1` Pod, `200m` CPU requests, and `256Mi` memory requests.

---

### 🛠️ Part 3: Automating Defaults with LimitRange

Requiring developers to manually specify `requests` and `limits` on every single Pod manifest creates friction. A **LimitRange** automatically injects default requests/limits into any container that omits them, while also enforcing per-container `min` and `max` boundaries.

1. **Create `alpha-limitrange.yaml`:**

   ```yaml
   apiVersion: v1
   kind: LimitRange
   metadata:
     name: alpha-default-limits
     namespace: team-alpha
   spec:
     limits:
       - type: Container
         default:
           cpu: "200m"
           memory: "256Mi"
         defaultRequest:
           cpu: "100m"
           memory: "128Mi"
         max:
           cpu: "500m"
           memory: "512Mi"
         min:
           cpu: "50m"
           memory: "64Mi"
   ```

2. **Apply the LimitRange:**

   ```bash
   kubectl apply -f alpha-default-limits.yaml
   ```

3. **Retry deploying a Pod without specifying resources:**
   ```bash
   kubectl run auto-sized-pod --image=nginx:1.25-alpine -n team-alpha
   ```
   _Checkpoint:_ This time the Pod is admitted! Run `kubectl describe pod auto-sized-pod -n team-alpha` and verify that the LimitRange admission controller automatically injected:
   - `Limits: cpu: 200m, memory: 256Mi`
   - `Requests: cpu: 100m, memory: 128Mi`

---

### 🚨 Part 4: Troubleshooting Quota & Limit Violations

Create a file named `broken-workloads.yaml` containing two Pods targeting `team-alpha`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: greedy-container
  namespace: team-alpha
spec:
  containers:
    - name: app
      image: nginx:1.25-alpine
      resources:
        requests:
          cpu: "100m"
          memory: "128Mi"
        limits:
          cpu: "800m"
          memory: "256Mi"
---
apiVersion: v1
kind: Pod
metadata:
  name: fourth-pod
  namespace: team-alpha
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sleep", "3600"]
```

1. **Attempt to apply `broken-workloads.yaml`:**

   ```bash
   kubectl apply -f broken-workloads.yaml
   ```

2. **Your Debugging Tasks:**
   - **Task A (`greedy-container`):** Inspect the API server error message returned for `greedy-container`. Why was it rejected? _(Hint: Compare its `limits.cpu` against the `LimitRange` `max` constraint)._ Update `limits.cpu` to `"300m"` so it satisfies both the `LimitRange` and remaining `ResourceQuota`, then re-apply.
   - **Task B (`fourth-pod`):** After `greedy-container` is running, observe why `fourth-pod` is still rejected when re-applying `broken-workloads.yaml`. _(Hint: Run `kubectl describe resourcequota -n team-alpha` to compare current Pod count against the `pods: "3"` hard cap)._ Update `pods` in `alpha-quota.yaml` from `"3"` to `"5"`, apply `alpha-quota.yaml`, and re-apply `broken-workloads.yaml` so `fourth-pod` starts running.

---

### 🧪 Part 5: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 6: Cleanup

1. **Reset your default `kubectl` context back to `default`:**

   ```bash
   kubectl config set-context --current --namespace=default
   ```

2. **Delete the lab namespaces** (deleting a namespace cascades and deletes all Pods, ResourceQuotas, and LimitRanges inside it):
   ```bash
   kubectl delete namespace team-alpha team-beta
   ```

---

### ✅ Lab Verification Checklist

- [ ] Created `team-alpha` imperatively and `team-beta` declaratively with labels.
