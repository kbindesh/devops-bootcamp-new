# Module 03: Networking and Ingress

## Module Details

- **Module**: `06-kubernetes/03-networking-and-ingress`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system` and built-in Traefik Ingress controller)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers internal and external Kubernetes traffic routing on a single-node K3s cluster running on Ubuntu 24.04 EC2: exposing Pods with **ClusterIP** and **NodePort** Services, inspecting backing endpoints and DNS resolution, and configuring host- and path-based HTTP routing with **Ingress** resources. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/03-networking-and-ingress/
├── README.md
├── lab-01-services-clusterip-nodeport/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-02-ingress-routing/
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
   | Services: ClusterIP & NodePort    |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Ingress host & path-based routing |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                    | Core Topics                                                                                                                              |
| :------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-services-clusterip-nodeport`](./lab-01-services-clusterip-nodeport/README.md) | `ClusterIP` and `NodePort` Services, `port` vs `targetPort` vs `nodePort`, selector-to-endpoint binding, in-cluster CoreDNS resolution   |
| [`lab-02-ingress-routing`](./lab-02-ingress-routing/README.md)                         | `Ingress` (`networking.k8s.io/v1`), `ingressClassName`, host and `Prefix` / `Exact` path rules, backend Service and port troubleshooting |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`) and K3s's default Traefik Ingress controller running in `kube-system` for `lab-02-ingress-routing`.
- **Tools**: `bash`, `curl`, and standard Ubuntu utilities.
- **EC2 networking**: Test `NodePort` (`30000`–`32767`) and HTTP Ingress endpoints locally on the EC2 host via `localhost` / node IP unless you explicitly open those ports in the EC2 security group.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level setup and defaults differ:

| Host Item                    | Single-Node K3s                  | `kubeadm` Cluster                                     |
| :--------------------------- | :------------------------------- | :---------------------------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`      | `/etc/kubernetes/admin.conf`                          |
| **Node `systemd` unit**      | `journalctl -u k3s`              | `journalctl -u kubelet`                               |
| **Control-plane components** | Bundled inside `k3s.service`     | Static Pods in `kube-system`                          |
| **Ingress controller**       | Traefik bundled in `kube-system` | Installed separately (e.g., ingress-nginx or Traefik) |
| **Service restart**          | `sudo systemctl restart k3s`     | `sudo systemctl restart kubelet`                      |
| **Metrics Server**           | Bundled in `kube-system`         | Installed separately                                  |

## Running Any Lab

```bash
cd 06-kubernetes/03-networking-and-ingress/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
