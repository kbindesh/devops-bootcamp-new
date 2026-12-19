# Module 05: Storage and StatefulSets

## Module Details

- **Module**: `06-kubernetes/05-storage-and-statefulsets`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system` and built-in `local-path` StorageClass)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers persistent storage and stateful workloads on a single-node K3s cluster running on Ubuntu 24.04 EC2: binding **PersistentVolumes** and **PersistentVolumeClaims**, running ordered Pods with stable network identities and per-replica storage using **StatefulSets** and **headless Services**, and managing safe upgrades and voluntary disruptions with **StatefulSet rolling updates** and **PodDisruptionBudgets**. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/05-storage-and-statefulsets/
├── README.md
├── lab-01-volumes-and-pv-pvc/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-statefulsets-and-headless-services/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-03-statefulset-rolling-updates-and-pdb/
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
   | Volumes, PV, PVC & StorageClass   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | StatefulSets & headless Services  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03                            |
   | StatefulSet rollouts & PDBs       |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                                    | Core Topics                                                                                                                                              |
| :----------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-volumes-and-pv-pvc`](./lab-01-volumes-and-pv-pvc/README.md)                                   | `emptyDir`, `PersistentVolume`, `PersistentVolumeClaim`, dynamic provisioning with `local-path`, access modes, reclaim policies, fixing `Pending` claims |
| [`lab-02-statefulsets-and-headless-services`](./lab-02-statefulsets-and-headless-services/README.md)   | `StatefulSet` ordinal identities (`<pod>-0`, `<pod>-1`), headless `Service` (`clusterIP: None`), per-Pod DNS records, `volumeClaimTemplates`             |
| [`lab-03-statefulset-rolling-updates-and-pdb`](./lab-03-statefulset-rolling-updates-and-pdb/README.md) | `RollingUpdate` with `partition`, staged canary updates, `OnDelete` vs automatic rollouts, `PodDisruptionBudget` (`minAvailable` / `maxUnavailable`)     |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`) and K3s's default `local-path` provisioner running in `kube-system`.
- **Tools**: `bash` and standard Ubuntu utilities.
- **Cleanup**: Delete leftover `PersistentVolumeClaim` objects after finishing each lab because `StatefulSet` deletion does not automatically remove PVCs created by `volumeClaimTemplates`.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level setup and storage defaults differ:

| Host Item                    | Single-Node K3s                       | `kubeadm` Cluster                                     |
| :--------------------------- | :------------------------------------ | :---------------------------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`           | `/etc/kubernetes/admin.conf`                          |
| **Node `systemd` unit**      | `journalctl -u k3s`                   | `journalctl -u kubelet`                               |
| **Control-plane components** | Bundled inside `k3s.service`          | Static Pods in `kube-system`                          |
| **Default StorageClass**     | `local-path` bundled in `kube-system` | None by default (install a CSI driver or provisioner) |
| **Service restart**          | `sudo systemctl restart k3s`          | `sudo systemctl restart kubelet`                      |
| **Metrics Server**           | Bundled in `kube-system`              | Installed separately                                  |

## Running Any Lab

```bash
cd 06-kubernetes/05-storage-and-statefulsets/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
