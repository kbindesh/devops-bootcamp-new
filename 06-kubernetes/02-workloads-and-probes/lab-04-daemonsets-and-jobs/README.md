# Module 06: Kubernetes

## Section 02: Workloads and Probes

### Lab 04: DaemonSets, Jobs, and CronJobs

> **Curriculum Path:** `06-kubernetes/02-workloads-and-probes/lab-04-daemonsets-and-jobs`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Deploy node-level agents across every cluster node using **DaemonSets** (and inspect built-in K3s DaemonSets).
- Run finite batch tasks to completion using **Jobs** with custom `completions`, `parallelism`, and `backoffLimit` settings.
- Schedule recurring automated tasks using **CronJobs** (`kubectl create cronjob`) and trigger manual test runs on demand.
- Troubleshoot a runaway failing Job caused by an improper `restartPolicy` and missing `backoffLimit`.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Lab 03 (`lab-03-hpa-autoscaling`)**.

---

### 🛠️ Part 1: DaemonSets (Node-Level System Agents)

Unlike a Deployment that spreads `N` replicas arbitrarily across the cluster, a **DaemonSet** ensures that **one copy of a Pod runs on every node** (or a targeted subset of nodes). When a new node joins the cluster, the DaemonSet automatically schedules a Pod onto it—ideal for log shippers (Fluent Bit), monitoring agents (Node Exporter), and CNI plugins.

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/02-workloads-and-probes/lab-04 && cd ~/k8s-labs/02-workloads-and-probes/lab-04
```

#### 1.2 Inspecting Built-In DaemonSets in K3s

1. **List existing DaemonSets across all namespaces:**
   ```bash
   kubectl get daemonsets -A
   ```
   _(Shorthand: `kubectl get ds -A` — notice K3s runs `svclb` load-balancer Pods as DaemonSets!)_

#### 1.3 Deploying a Custom Log-Collector DaemonSet

1. **Create a manifest named `node-agent-ds.yaml`:**

   ```yaml
   apiVersion: apps/v1
   kind: DaemonSet
   metadata:
     name: log-collector
     labels:
       app: log-collector
   spec:
     selector:
       matchLabels:
         app: log-collector
     template:
       metadata:
         labels:
           app: log-collector
       spec:
         containers:
         - name: fluent-agent
           image: busybox:1.36
           command:
           - /bin/sh
           - -c
           - "while true; do echo [\$(hostname)] Collecting node metrics...; sleep 15; done"
           resources:
             requests:
               cpu: "50m"
               memory: "64Mi"
             limits:
               cpu: "100m"
               memory: "128Mi"
   ```

2. **Apply the manifest and verify `DESIRED == CURRENT == READY` matches your node count:**
   ```bash
   kubectl apply -f node-agent-ds.yaml
   kubectl get ds log-collector
   kubectl get pods -l app=log-collector -o wide
   ```

---

### 🛠️ Part 2: Jobs (Finite Batch Processing)

Deployments and DaemonSets run continuously forever. A **Job** creates one or more Pods and tracks them until a specified number of Pods **successfully terminate** (`exit 0`)—ideal for database schema migrations, report generation, or batch data processing.

#### 2.1 Imperative-to-Declarative Job Creation

1. **Bootstrap a Job manifest using `--dry-run`:**

   ```bash
   kubectl create job pi-calculator --image=perl:5.34 --dry-run=client -o yaml -- perl -Mbignum=bpi -wle 'print bpi(500)' > pi-job.yaml
   ```

2. **Apply the Job and monitor it to completion:**

   ```bash
   kubectl apply -f pi-job.yaml
   kubectl get jobs -w
   ```

   _(Press `Ctrl+C` once `COMPLETIONS` shows `1/1`.)_

3. **Inspect the completed Pod and read its calculated output:**
   ```bash
   kubectl get pods -l job-name=pi-calculator
   kubectl logs job/pi-calculator
   ```
   _Checkpoint:_ Notice the Pod status is `Completed` (not `Running`), and the Job retains the Pod so you can inspect its logs.

#### 2.2 Parallel Batch Jobs (`completions` & `parallelism`)

1. **Create `parallel-batch-job.yaml`:**
   This Job processes **6 total work items** (`completions: 6`) running **2 Pods concurrently** (`parallelism: 2`):

   ```yaml
   apiVersion: batch/v1
   kind: Job
   metadata:
     name: batch-processor
   spec:
     completions: 6
     parallelism: 2
     backoffLimit: 3
     template:
       spec:
         restartPolicy: Never
         containers:
         - name: worker
           image: busybox:1.36
           command:
           - /bin/sh
           - -c
           - "echo Processing batch item on \$HOSTNAME; sleep 4; echo Done!"
   ```

2. **Apply and watch 2 Pods execute concurrently until `6/6` completions finish:**
   ```bash
   kubectl apply -f parallel-batch-job.yaml
   kubectl get pods -l job-name=batch-processor -w
   ```
   _(Press `Ctrl+C` once all 6 Pods show `Completed`.)_

---

### 🛠️ Part 3: CronJobs (Scheduled Recurring Tasks)

A **CronJob** creates Jobs on a repeating schedule using standard 5-field Linux cron syntax (`minute hour day-of-month month day-of-week`).

1. **Create a CronJob imperatively that runs every minute (`*/1 * * * *`):**

   ```bash
   kubectl create cronjob db-backup --image=busybox:1.36 --schedule="*/1 * * * *" -- /bin/sh -c "echo [\$(date)] Database snapshot completed!"
   ```

2. **Trigger an immediate manual Job from the CronJob without waiting for the next minute:**

   ```bash
   kubectl create job --from=cronjob/db-backup db-backup-manual
   ```

3. **Verify both the CronJob and the triggered Job:**
   ```bash
   kubectl get cronjobs
   kubectl get jobs
   kubectl logs job/db-backup-manual
   ```

---

### 🚨 Part 4: Troubleshooting a Broken Job

Create a file named `broken-job.yaml` representing a faulty data-migration Job:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: broken-migration
spec:
  backoffLimit: 2
  activeDeadlineSeconds: 30
  template:
    spec:
      restartPolicy: Never
      containers:
        - name: migrator
          image: busybox:1.36
          command:
            - /bin/sh
            - -c
            - "echo 'Connecting to DB...'; exit 1"
```

1. **Deploy the broken Job:**

   ```bash
   kubectl apply -f broken-job.yaml
   ```

2. **Wait ~15 seconds and inspect the Job and its Pods:**

   ```bash
   kubectl get job broken-migration
   kubectl get pods -l job-name=broken-migration
   kubectl describe job broken-migration
   ```

   _Checkpoint:_ Notice `backoffLimit: 2` caused Kubernetes to retry the failing container up to 3 total attempts (`1 initial + 2 retries`) before marking the Job `Failed` (`BackoffLimitExceeded`).

3. **Your Debugging Task:**
   - Because a Job's `spec.template` is **immutable** once created, delete the failed Job (`kubectl delete job broken-migration`).
   - Edit `broken-job.yaml` so the command succeeds (`echo 'Migration completed successfully!'; exit 0`).
   - Re-apply `broken-job.yaml` and confirm `kubectl get job broken-migration` reaches `1/1` Completions.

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
kubectl delete daemonset log-collector
kubectl delete cronjob db-backup
kubectl delete jobs pi-calculator batch-processor db-backup-manual broken-migration
```

---

### ✅ Lab Verification Checklist

- [ ] Deployed `log-collector` DaemonSet and confirmed 1 Pod per cluster node.
- [ ] Bootstrapped `pi-job.yaml` with `--dry-run=client -o yaml` and verified `1/1` completion.
- [ ] Configured a parallel batch Job (`completions: 6`, `parallelism: 2`).
- [ ] Created a `db-backup` CronJob and triggered a manual run using `kubectl create job --from=cronjob/...`.
- [ ] Diagnosed a `BackoffLimitExceeded` Job failure and replaced the immutable Job spec with a passing command.
