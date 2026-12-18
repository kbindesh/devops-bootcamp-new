# Module 06: Kubernetes

## Section 02: Workloads and Probes

### Lab 05: Pod Scheduling, Taints, Tolerations, and Affinity

> **Curriculum Path:** `06-kubernetes/02-workloads-and-probes/lab-05-scheduling-and-affinity`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Constrain Pod placement to specific hardware or zones using node labels and **`nodeSelector`**.
- Repel general workloads from dedicated nodes using **Taints** and grant scheduling exceptions using **Tolerations**.
- Express hard and soft scheduling preferences using **Node Affinity** (`requiredDuringSchedulingIgnoredDuringExecution` vs. `preferredDuringSchedulingIgnoredDuringExecution`).
- Co-locate or spread Pods across topology domains using **Pod Affinity** and **Pod Anti-Affinity**.
- Diagnose and resolve unschedulable `Pending` Pods caused by taint/toleration or node-selector mismatches.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Lab 04 (`lab-04-daemonsets-and-jobs`)**.

---

### 🛠️ Part 1: Node Labels & `nodeSelector`

The simplest way to constrain a Pod to run on specific nodes (such as GPU instances or SSD-backed nodes) is by matching node labels with `nodeSelector`.

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/02-workloads-and-probes/lab-05 && cd ~/k8s-labs/02-workloads-and-probes/lab-05
```

#### 1.2 Inspecting & Labeling Cluster Nodes

1. **Capture your target node name into a shell variable** (works on both single-node and multi-node K3s clusters):

   ```bash
   TARGET_NODE=\$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
   echo "Target Node: \$TARGET_NODE"
   ```

2. **Label the node to simulate fast SSD storage:**
   ```bash
   kubectl label node "\$TARGET_NODE" disktype=ssd
   kubectl get nodes --show-labels | grep disktype
   ```

#### 1.3 Scheduling a Pod with `nodeSelector`

1. **Create `ssd-pod.yaml`:**

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: cache-ssd-pod
   spec:
     nodeSelector:
       disktype: ssd
     containers:
       - name: redis
         image: redis:7-alpine
   ```

2. **Apply the manifest and confirm the Pod is scheduled onto your labeled node:**
   ```bash
   kubectl apply -f ssd-pod.yaml
   kubectl get pod cache-ssd-pod -o wide
   ```

---

### 🛠️ Part 2: Taints and Tolerations

While `nodeSelector` _attracts_ Pods to a node, **Taints** allow a node to _repel_ a set of Pods unless those Pods carry a matching **Toleration**.

#### 2.1 Tainting a Node for Dedicated Workloads

1. **Apply a `NoSchedule` taint (`dedicated=payments:NoSchedule`) to your target node:**

   ```bash
   kubectl taint nodes "\$TARGET_NODE" dedicated=payments:NoSchedule
   ```

2. **Deploy a standard Pod WITHOUT a toleration:**

   ```bash
   kubectl run general-web --image=nginx:1.25-alpine
   kubectl get pod general-web
   ```

   _Checkpoint:_ On a single-node K3s cluster, `general-web` remains `Pending` because the only available node repels it! (On a multi-node cluster, it avoids `$TARGET_NODE`.)

3. **Inspect the scheduler's rejection message:**

   ```bash
   kubectl describe pod general-web | grep -A 5 "Events:"
   ```

   _Expected Event:_ `0/1 nodes are available: 1 node(s) had untolerated taint {dedicated: payments}.`

4. **Clean up `general-web` before continuing:**
   ```bash
   kubectl delete pod general-web
   ```

#### 2.2 Deploying a Pod WITH a Matching Toleration

1. **Create `tolerated-pod.yaml`:**

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: payment-processor
   spec:
     tolerations:
       - key: "dedicated"
         operator: "Equal"
         value: "payments"
         effect: "NoSchedule"
     containers:
       - name: processor
         image: nginx:1.25-alpine
   ```

2. **Apply and verify `payment-processor` schedules and reaches `Running`:**

   ```bash
   kubectl apply -f tolerated-pod.yaml
   kubectl get pod payment-processor -o wide
   ```

3. **Remove the taint from your node so subsequent labs schedule normally:**
   ```bash
   kubectl taint nodes "\$TARGET_NODE" dedicated=payments:NoSchedule-
   ```

---

### 🛠️ Part 3: Node Affinity & Pod Anti-Affinity

**Node Affinity** upgrades `nodeSelector` with expressive operators (`In`, `NotIn`, `Exists`) and distinguishes between **hard rules** (`requiredDuringScheduling...`) and **soft preferences** (`preferredDuringScheduling...`). **Pod Anti-Affinity** ensures high availability by spreading replicas across separate nodes or availability zones.

1. **Create `affinity-deploy.yaml`:**
   This Deployment requires nodes with `disktype in (ssd, nvme)` and prefers co-locating near `cache-ssd-pod` (`app=cache` style topology):

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: web-affinity
   spec:
     replicas: 2
     selector:
       matchLabels:
         app: web-affinity
     template:
       metadata:
         labels:
           app: web-affinity
       spec:
         affinity:
           nodeAffinity:
             requiredDuringSchedulingIgnoredDuringExecution:
               nodeSelectorTerms:
                 - matchExpressions:
                     - key: disktype
                       operator: In
                       values:
                         - ssd
                         - nvme
             preferredDuringSchedulingIgnoredDuringExecution:
               - weight: 80
                 preference:
                   matchExpressions:
                     - key: kubernetes.io/os
                       operator: In
                       values:
                         - linux
         containers:
           - name: nginx
             image: nginx:1.25-alpine
   ```

2. **Apply and verify both replicas schedule cleanly:**
   ```bash
   kubectl apply -f affinity-deploy.yaml
   kubectl rollout status deployment/web-affinity
   kubectl get pods -l app=web-affinity -o wide
   ```

---

### 🚨 Part 4: Troubleshooting Unschedulable Pods

Create a file named `broken-scheduling.yaml` containing a Pod stuck in `Pending`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: gpu-analytics-job
spec:
  nodeSelector:
    accelerator: nvidia-tesla-t4
  containers:
    - name: cuda-worker
      image: busybox:1.36
      command: ["sleep", "3600"]
```

1. **Deploy the Pod and check its status:**

   ```bash
   kubectl apply -f broken-scheduling.yaml
   kubectl get pod gpu-analytics-job
   ```

2. **Diagnose why the scheduler cannot place the Pod:**

   ```bash
   kubectl describe pod gpu-analytics-job | grep -A 5 "Events:"
   ```

   _Checkpoint:_ Confirm you see `0/1 nodes are available: 1 node(s) didn't match Pod's node affinity/selector.`

3. **Your Debugging Task:**
   - Label your cluster node (`$TARGET_NODE`) with `accelerator=nvidia-tesla-t4` (or update `broken-scheduling.yaml` to match an existing node label) so `gpu-analytics-job` transitions from `Pending` to `Running`.

---

### 🧪 Part 5: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 6: Cleanup

1. **Delete the lab workloads:**

   ```bash
   kubectl delete pod cache-ssd-pod payment-processor gpu-analytics-job
   kubectl delete deployment web-affinity
   ```

2. **Remove the custom labels added to your node:**
   ```bash
   TARGET_NODE=\$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')
   kubectl label node "\$TARGET_NODE" disktype- accelerator-
   ```

---

### ✅ Lab Verification Checklist

- [ ] Labeled a node and scheduled `cache-ssd-pod` using `nodeSelector`.
- [ ] Applied a `NoSchedule` taint, verified Pod repulsion, and scheduled `payment-processor` using a matching Toleration.
- [ ] Deployed `web-affinity` using `requiredDuringScheduling` and `preferredDuringScheduling` Node Affinity rules.
- [ ] Diagnosed and resolved a `Pending` `nodeSelector` mismatch on `gpu-analytics-job`.
- [ ] Cleaned up all Pods, Deployments, and custom node labels/taints.
