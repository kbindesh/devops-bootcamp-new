# Lab 02: Container Logs, Previous Restarts, and K3s Node Journald

## Lab Details

- **Module**: `06-kubernetes/07-observability-and-logging/lab-02-container-logs-previous-and-node-journald`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (`k3s.service` managed by `systemd` / `journald`)
- **Namespace**: `logs-lab`

## Lab Description

This hands-on lab covers reading container `stdout` and `stderr` logs across **multi-container Pods**, inspecting crash output from terminated containers with **`kubectl logs --previous`**, and checking node and control-plane logs on Ubuntu 24.04 EC2 with **`journalctl -u k3s`** and `/var/log/pods/`. You finish by diagnosing and repairing a broken deployment that exits with code `1` when `APP_ENV` is not `prod` and writes runtime logs to a local file instead of `stdout`.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/lab-02-container-logs-previous-and-node-journald/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-multicontainer-logger.yaml
│   └── 03-broken-crash-logger.yaml
└── solutions/
    └── crash-logger-fixed.yaml
```

## Lab Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | 1. Inspect k3s node logs          |
   |    journalctl -u k3s & /var/log   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 2. Apply manifests/01..02         |
   |    - logs-lab namespace           |
   |    - multi-container stdout logs  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 3. Apply manifests/03 (BROKEN)    |
   |    crash-logger writes error &    |
   |    exits 1 (CrashLoopBackOff)     |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 4. Read --previous logs & fix     |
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
- **Host Log Access**: `sudo` access on the Ubuntu 24.04 EC2 host to inspect `journalctl -u k3s` and `/var/log/pods/`.
- **Tools**: `kubectl`, `bash`, `journalctl`, and standard Ubuntu utilities.

## Step 1: Inspect Single-Node K3s Logs on Ubuntu 24.04

K3s runs the control plane and kubelet inside a single `systemd` unit named `k3s`. View recent node logs and container log directories on the EC2 host:

```bash
sudo journalctl -u k3s -n 25 --no-pager
sudo ls -la /var/log/pods | head -n 15
```

> **K3s vs `kubeadm` note**: All `kubectl logs` commands and `/var/log/pods/` stay identical on `kubeadm`. On a `kubeadm` host, use `export KUBECONFIG=/etc/kubernetes/admin.conf`, check kubelet with `sudo journalctl -u kubelet`, and read control-plane component logs from static Pods in `kube-system`.

## Step 2: Apply Working Multi-Container Logging Manifests

Apply the namespace and multi-container logger workload:

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-multicontainer-logger.yaml
```

Query logs by container name, label selector, prefix, and tail window:

```bash
kubectl get pods -n logs-lab
kubectl logs multi-logger -n logs-lab -c api --tail=5
kubectl logs multi-logger -n logs-lab -c worker --tail=5
kubectl logs -n logs-lab -l app=multi-logger --all-containers --prefix
```

K3s captures container `stdout` and `stderr` automatically under `/var/log/pods/`, so `kubectl logs` works without extra volumes. (File-based log rotation and sidecar shipping are covered in Lab 03.)

## Step 3: Deploy the Broken Crash-Logging Lab

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/03-broken-crash-logger.yaml
sleep 12
kubectl get pods -n logs-lab -l app=crash-logger
kubectl logs -n logs-lab -l app=crash-logger --previous
```

Inspect why `crash-logger` fails:

1. `APP_ENV` is set to `dev` instead of `prod`, so the process logs an error to `stderr` and exits with code `1` (`CrashLoopBackOff`).
2. `LOG_TARGET` is set to `file` instead of `stdout`, sending normal runtime log lines to `/tmp/app.log` where `kubectl logs` cannot see them.

## Step 4: Fix the Challenge Deployment

Update Deployment `crash-logger` in namespace `logs-lab` (either with `kubectl edit deployment crash-logger -n logs-lab` or by applying `solutions/crash-logger-fixed.yaml`) so that:

- `APP_ENV` is `prod`.
- `LOG_TARGET` is `stdout`.
- The new Pod reaches `1/1 Ready` with `0` restarts and emits `status=healthy env=prod` to `stdout`.

```bash
kubectl apply -f solutions/crash-logger-fixed.yaml
kubectl rollout status deployment/crash-logger -n logs-lab
kubectl logs -n logs-lab -l app=crash-logger --tail=5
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
