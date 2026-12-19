# Module 01: Cluster Setup and Pods

## Module Details

- **Module**: `06-kubernetes/01-cluster-setup-and-pods`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system`)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module introduces standing up a single-node **K3s** cluster on Ubuntu 24.04 EC2 and working with core Kubernetes primitives: creating and troubleshooting **Pods**, isolating workloads with **Namespaces** and **ResourceQuotas**, and organizing or targeting objects with **Labels** and **Selectors**. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/01-cluster-setup-and-pods/
├── README.md
├── lab-01-setup-k3s-ubuntu24/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-pods-and-debugging/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-03-namespaces-and-quotas/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-04-labels-and-selectors/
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
   | Single-node K3s setup & kubectl   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Pod lifecycle, exec & debugging   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03                            |
   | Namespaces, ResourceQuota & limits|
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-04                            |
   | Labels, equality & set selectors  |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                        | Core Topics                                                                                                                           |
| :------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------ |
| [`lab-01-setup-k3s-ubuntu24`](./lab-01-setup-k3s-ubuntu24/README.md)       | Installing single-node K3s on Ubuntu 24.04 EC2, configuring `KUBECONFIG`, verifying node readiness and `kube-system` components       |
| [`lab-02-pods-and-debugging`](./lab-02-pods-and-debugging/README.md)       | Declarative Pod specs, container status checks, `kubectl describe`, `kubectl logs`, `kubectl exec`, fixing image and command failures |
| [`lab-03-namespaces-and-quotas`](./lab-03-namespaces-and-quotas/README.md) | Namespace isolation, `ResourceQuota` and `LimitRange` enforcement, resolving quota rejections and missing resource requests/limits    |
| [`lab-04-labels-and-selectors`](./lab-04-labels-and-selectors/README.md)   | Metadata labels, equality-based and set-based selectors (`-l`), matching Service and controller selectors to Pods                     |

## Prerequisites

- **Host**: Ubuntu 24.04 EC2 instance with `sudo` access and outbound internet access for K3s installation and container image pulls.
- **Cluster**: Configured during `lab-01-setup-k3s-ubuntu24` with `kubectl` pointing at `/etc/rancher/k3s/k3s.yaml` (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`).
- **Tools**: `bash`, `curl`, and standard Ubuntu utilities.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level setup and paths differ:

| Host Item                    | Single-Node K3s              | `kubeadm` Cluster                |
| :--------------------------- | :--------------------------- | :------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`  | `/etc/kubernetes/admin.conf`     |
| **Node `systemd` unit**      | `journalctl -u k3s`          | `journalctl -u kubelet`          |
| **Control-plane components** | Bundled inside `k3s.service` | Static Pods in `kube-system`     |
| **Service restart**          | `sudo systemctl restart k3s` | `sudo systemctl restart kubelet` |
| **Metrics Server**           | Bundled in `kube-system`     | Installed separately             |

## Running Any Lab

```bash
cd 06-kubernetes/01-cluster-setup-and-pods/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
