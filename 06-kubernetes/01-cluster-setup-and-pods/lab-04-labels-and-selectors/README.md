# Module 06: Kubernetes

## Section 01: Cluster Setup and Pods

### Lab 04: Labels, Selectors & Annotations

> **Curriculum Path:** `06-kubernetes/01-cluster-setup-and-pods/lab-04-labels-and-selectors`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Attach, update, and remove **Labels** on Pods using both imperative CLI commands and declarative YAML manifests.
- Filter Kubernetes resources using **Equality-Based** (`=`, `!=`) and **Set-Based** (`in`, `notin`, `!`) label selectors.
- Use **Annotations** to attach non-identifying metadata (build info, owner contacts, release notes) for tooling and observability.
- Troubleshoot label mismatches that break workload targeting and bulk operations.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (Minikube, Kind, Docker Desktop, or a cloud cluster).
- `kubectl` installed and configured.
- Completion of **Lab 03 (`lab-03-namespaces-and-quotas`)**.

---

### 🛠️ Part 1: Imperative Label Management & Bootstrapping

Labels are key-value pairs attached to objects that Kubernetes uses to group, select, and wire resources together (such as Services routing traffic to Pods).

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/01-cluster-setup-and-pods/lab-04 && cd ~/k8s-labs/01-cluster-setup-and-pods/lab-04
```

#### 1.2 Deploying Labeled Pods Imperatively

1. **Launch three Pods with multi-tier labels (`app`, `tier`, `env`):**

   ```bash
   kubectl run frontend-prod --image=nginx:1.25-alpine --labels="app=store,tier=frontend,env=prod"
   kubectl run frontend-dev --image=nginx:1.25-alpine --labels="app=store,tier=frontend,env=dev"
   kubectl run backend-prod --image=redis:7-alpine --labels="app=store,tier=backend,env=prod"
   ```

2. **View all Pods alongside their labels:**

   ```bash
   kubectl get pods --show-labels
   ```

3. **Format specific label keys as custom output columns (`-L`):**
   ```bash
   kubectl get pods -L app,tier,env
   ```
   _Checkpoint:_ Notice how `-L` creates clean tabular columns for `APP`, `TIER`, and `ENV` without cluttering the screen.

#### 1.3 Modifying and Removing Labels on Live Pods

1. **Add a new label (`release=v1.0`) to `frontend-prod`:**

   ```bash
   kubectl label pod frontend-prod release=v1.0
   ```

2. **Overwrite an existing label using `--overwrite`:**

   ```bash
   kubectl label pod frontend-dev env=staging --overwrite
   ```

3. **Remove a label by appending a minus sign (`-`) to the key:**

   ```bash
   kubectl label pod frontend-prod release-
   ```

4. **Verify your label updates:**
   ```bash
   kubectl get pods -L app,tier,env,release
   ```

---

### 🛠️ Part 2: Querying with Equality-Based & Set-Based Selectors

Kubernetes provides two selector syntaxes to filter resources dynamically.

#### 2.1 Equality-Based Selectors (`=`, `==`, `!=`)

1. **Find all Pods in the `prod` environment:**

   ```bash
   kubectl get pods -l env=prod -L app,tier,env
   ```

2. **Find all Pods that are NOT in `prod`:**

   ```bash
   kubectl get pods -l 'env!=prod' -L app,tier,env
   ```

3. **Combine multiple criteria (logical `AND` using commas):**
   ```bash
   kubectl get pods -l app=store,tier=frontend,env=staging -L app,tier,env
   ```

#### 2.2 Set-Based Selectors (`in`, `notin`, key existence)

Set-based selectors allow matching against multiple values simultaneously—similar to SQL `IN` clauses.

1. **Find Pods where `env` is either `prod` OR `staging`:**

   ```bash
   kubectl get pods -l 'env in (prod,staging)' -L app,tier,env
   ```

2. **Find Pods where `tier` is NOT `backend`:**

   ```bash
   kubectl get pods -l 'tier notin (backend)' -L app,tier,env
   ```

3. **Find all Pods that have the `app` label key defined (regardless of value):**
   ```bash
   kubectl get pods -l 'app' -L app,tier,env
   ```

---

### 🛠️ Part 3: Declarative Labels & Annotations

Unlike labels, **Annotations** cannot be used to select or filter objects. Instead, they store arbitrary metadata (Git commit SHAs, team Slack channels, ingress controller rules, or build timestamps) for humans and automation tools.

1. **Create a manifest named `annotated-api.yaml`:**

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: payment-api
     labels:
       app: store
       tier: backend
       env: prod
       version: v2.1.0
     annotations:
       owner: "payments-team@example.com"
       git-commit: "a8f92c1"
       deployment-notes: "PCI-DSS compliant build with TLS 1.3 enforced"
   spec:
     containers:
       - name: api
         image: nginx:1.25-alpine
         ports:
           - containerPort: 80
   ```

2. **Apply the manifest:**

   ```bash
   kubectl apply -f annotated-api.yaml
   ```

3. **Add an annotation imperatively to a live Pod:**

   ```bash
   kubectl annotate pod payment-api oncall-slack="#alerts-payments"
   ```

4. **Inspect the Pod's annotations:**
   ```bash
   kubectl describe pod payment-api | grep -A 6 "Annotations:"
   ```
   _(Or extract a specific annotation using `jsonpath`:)_
   ```bash
   kubectl get pod payment-api -o jsonpath='{.metadata.annotations.git-commit}{"\n"}'
   ```

---

### 🚨 Part 4: Troubleshooting Label & Selector Mismatches

Create a file named `misconfigured-pods.yaml` representing a microservice rollout where two Pods have subtle metadata bugs:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: auth-service-01
  labels:
    app: auth-svc
    env: prod
    tier: backend
spec:
  containers:
    - name: auth
      image: nginx:1.25-alpine
---
apiVersion: v1
kind: Pod
metadata:
  name: auth-service-02
  labels:
    app: auth-service
    env: production
    tier: back-end
spec:
  containers:
    - name: auth
      image: nginx:1.25-alpine
```

1. **Deploy the Pods:**

   ```bash
   kubectl apply -f misconfigured-pods.yaml
   ```

2. **Simulate a production routing query:**
   Your load balancer selects Pods using:

   ```bash
   kubectl get pods -l app=auth-service,env=prod,tier=backend
   ```

   _Checkpoint:_ Notice that **zero Pods match** (`No resources found`), even though both Pods are Running!

3. **Your Debugging Tasks:**
   - **Task A (`auth-service-01`):** Identify which label key/value prevented it from matching `app=auth-service,env=prod,tier=backend`. Fix it either imperatively (`kubectl label --overwrite`) or by updating `misconfigured-pods.yaml`.
   - **Task B (`auth-service-02`):** Identify the two label typos preventing it from matching `app=auth-service,env=prod,tier=backend`. Fix them and re-verify with:
     ```bash
     kubectl get pods -l app=auth-service,env=prod,tier=backend
     ```
     Both `auth-service-01` and `auth-service-02` must appear in the output.

---

### 🧪 Part 5: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 6: Cleanup

Delete all Pods created during this lab using a single label-selector command:

```bash
kubectl delete pods -l 'app in (store,auth-service)'
```

Verify no lab Pods remain:

```bash
kubectl get pods
```

---

### ✅ Lab Verification Checklist

- [ ] Created, updated (`--overwrite`), and removed (`key-`) labels imperatively.
- [ ] Filtered Pods using both equality-based (`=`, `!=`) and set-based (`in`, `notin`) selectors.
- [ ] Deployed `payment-api` with declarative and imperative annotations and extracted metadata via `jsonpath`.
- [ ] Diagnosed and fixed label mismatches on `auth-service-01` and `auth-service-02`.
- [ ] Performed bulk Pod deletion using a set-based label selector.
