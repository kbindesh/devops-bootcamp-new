# Module 04: Configuration and Secrets

## Module Details

- **Module**: `06-kubernetes/04-configuration-and-secrets`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system`)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers decoupling application configuration and sensitive values from container images on a single-node K3s cluster running on Ubuntu 24.04 EC2: injecting non-sensitive settings via **ConfigMaps** (environment variables and mounted files), managing credentials with **Secrets**, and applying baseline Pod and container **securityContext** hardening. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/04-configuration-and-secrets/
├── README.md
├── lab-01-configmaps/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-02-secrets-and-security/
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
   | ConfigMaps: env vars & mounts     |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Secrets & Pod securityContext     |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                      | Core Topics                                                                                                                                                        |
| :----------------------------------------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-configmaps`](./lab-01-configmaps/README.md)                     | Creating `ConfigMap` objects, `envFrom` and `valueFrom.configMapKeyRef`, volume mounts with `subPath`, handling missing keys and update behavior                   |
| [`lab-02-secrets-and-security`](./lab-02-secrets-and-security/README.md) | `Opaque` and TLS `Secret` resources, base64 encoding vs encryption, read-only Secret mounts, `runAsNonRoot`, `readOnlyRootFilesystem`, dropping Linux capabilities |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`).
- **Tools**: `bash`, `base64`, and standard Ubuntu utilities.
- **Cleanup**: Delete each lab namespace after finishing so temporary `ConfigMap` and `Secret` objects do not linger between exercises.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level setup and defaults differ:

| Host Item                    | Single-Node K3s                             | `kubeadm` Cluster                             |
| :--------------------------- | :------------------------------------------ | :-------------------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`                 | `/etc/kubernetes/admin.conf`                  |
| **Node `systemd` unit**      | `journalctl -u k3s`                         | `journalctl -u kubelet`                       |
| **Control-plane components** | Bundled inside `k3s.service`                | Static Pods in `kube-system`                  |
| **Secret encryption flag**   | `--secrets-encryption` in K3s server config | `EncryptionConfiguration` on `kube-apiserver` |
| **Service restart**          | `sudo systemctl restart k3s`                | `sudo systemctl restart kubelet`              |
| **Metrics Server**           | Bundled in `kube-system`                    | Installed separately                          |

## Running Any Lab

```bash
cd 06-kubernetes/04-configuration-and-secrets/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
