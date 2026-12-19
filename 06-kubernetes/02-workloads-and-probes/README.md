# Module 02: Workloads and Probes

## Module Details

- **Module**: `06-kubernetes/02-workloads-and-probes`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system`)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers managing Kubernetes workload controllers, container health checks, autoscaling, and Pod placement on a single-node K3s cluster running on Ubuntu 24.04 EC2: rolling updates and rollbacks with **Deployments**, gating traffic and restarts with **readiness and liveness probes**, scaling replicas with **HorizontalPodAutoscaler**, running node-level and batch tasks with **DaemonSets and Jobs**, and controlling placement with **scheduling rules and affinity**. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/02-workloads-and-probes/
├── README.md
├── lab-01-deployments-rollouts/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-readiness-liveness-probes/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-03-hpa-autoscaling/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-04-daemonsets-and-jobs/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-05-scheduling-and-affinity/
    ├── README.md
    ├── lab-verify.sh
    ├── manifests/
    └── solutions/
```

## Module Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | lab-01                            |
   | Deployments, rollouts & rollbacks |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Readiness & liveness probes       |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03                            |
   | HorizontalPodAutoscaler & metrics |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-04                            |
   | DaemonSets, Jobs & CronJobs       |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-05                            |
   | Node selectors, taints & affinity |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                | Core Topics                                                                                                                                        |
| :--------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-deployments-rollouts`](./lab-01-deployments-rollouts/README.md)           | Declarative Deployments, ReplicaSet revisions, rolling update strategy (`maxSurge`, `maxUnavailable`), `kubectl rollout status` and `undo`         |
| [`lab-02-readiness-liveness-probes`](./lab-02-readiness-liveness-probes/README.md) | HTTP, TCP, and exec `readinessProbe` and `livenessProbe` checks, endpoint removal vs container restarts, fixing failing probe paths and ports      |
| [`lab-03-hpa-autoscaling`](./lab-03-hpa-autoscaling/README.md)                     | `HorizontalPodAutoscaler` (`autoscaling/v2`), CPU resource requests required for utilization targets, load generation against K3s `metrics-server` |
| [`lab-04-daemonsets-and-jobs`](./lab-04-daemonsets-and-jobs/README.md)             | Per-node `DaemonSet` scheduling, finite `Job` completion (`completions`, `parallelism`, `backoffLimit`), and scheduled `CronJob` specs             |
| [`lab-05-scheduling-and-affinity`](./lab-05-scheduling-and-affinity/README.md)     | `nodeSelector`, `nodeAffinity`, `podAffinity` / `podAntiAffinity`, taints and tolerations, resolving `Pending` unschedulable Pods                  |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`) and default `metrics-server` running in `kube-system` for `lab-03-hpa-autoscaling`.
- **Tools**: `bash` and standard Ubuntu utilities.
- **Resource headroom**: Clean up each lab namespace before moving to the next lab so autoscaling and batch workloads stay within single-node EC2 memory limits.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level setup and defaults differ:

| Host Item                    | Single-Node K3s              | `kubeadm` Cluster                |
| :--------------------------- | :--------------------------- | :------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`  | `/etc/kubernetes/admin.conf`     |
| **Node `systemd` unit**      | `journalctl -u k3s`          | `journalctl -u kubelet`          |
| **Control-plane components** | Bundled inside `k3s.service` | Static Pods in `kube-system`     |
| **Service restart**          | `sudo systemctl restart k3s` | `sudo systemctl restart kubelet` |
| **Metrics Server**           | Bundled in `kube-system`     | Installed separately             |

## Running Any Lab

```bash
cd 06-kubernetes/02-workloads-and-probes/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
