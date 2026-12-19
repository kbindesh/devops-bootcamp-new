# Module 06: Authentication and RBAC

## Module Details

- **Module**: `06-kubernetes/06-authentication-and-rbac`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system` and built-in `kube-router` network policy controller)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers identity, access control, privilege guardrails, and network isolation on a single-node K3s cluster running on Ubuntu 24.04 EC2: onboarding users with **TLS client certificates and CSRs**, managing **kubeconfig contexts and authentication methods**, scoping permissions with **Roles, RoleBindings, ClusterRoles, and aggregation**, issuing short-lived workload credentials via **ServiceAccounts and projected tokens**, auditing and blocking **privilege escalation**, and enforcing pod-to-pod traffic rules with **NetworkPolicies**. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/06-authentication-and-rbac/
├── README.md
├── lab-01-tls-certificates-and-csr-onboarding/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-authentication-methods-and-kubeconfig-contexts/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-03-roles-rolebindings-and-namespace-rbac/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-04-clusterroles-aggregation-and-multi-team-isolation/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-05-serviceaccounts-projected-tokens-and-pod-identity/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-06-privilege-escalation-guardrails-and-rbac-auditing/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-07-networkpolicies-and-zero-trust-isolation/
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
   | TLS client certs & CSR approval   |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Auth methods & kubeconfig switch  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03                            |
   | Roles, RoleBindings & ns RBAC     |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-04                            |
   | ClusterRoles, aggregation & teams |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-05                            |
   | ServiceAccounts & projected JWTs  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-06                            |
   | Escalation guardrails & auditing  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-07                            |
   | NetworkPolicies & zero-trust      |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                                                                | Core Topics                                                                                                                                                                |
| :--------------------------------------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-tls-certificates-and-csr-onboarding`](./lab-01-tls-certificates-and-csr-onboarding/README.md)                             | Generating client keys and CSRs (`openssl`), `CertificateSigningRequest` (`certificates.k8s.io/v1`), approval, extracting signed certificates                              |
| [`lab-02-authentication-methods-and-kubeconfig-contexts`](./lab-02-authentication-methods-and-kubeconfig-contexts/README.md)       | X.509 client cert and bearer-token auth, `kubectl config set-credentials` / `set-context`, switching contexts safely without editing cluster-admin defaults                |
| [`lab-03-roles-rolebindings-and-namespace-rbac`](./lab-03-roles-rolebindings-and-namespace-rbac/README.md)                         | Namespace-scoped `Role` and `RoleBinding` rules (`apiGroups`, `resources`, `resourceNames`, `verbs`), checking access with `kubectl auth can-i`                            |
| [`lab-04-clusterroles-aggregation-and-multi-team-isolation`](./lab-04-clusterroles-aggregation-and-multi-team-isolation/README.md) | `ClusterRole` and `ClusterRoleBinding`, `aggregationRule` label selectors, binding a `ClusterRole` per namespace via `RoleBinding` for team isolation                      |
| [`lab-05-serviceaccounts-projected-tokens-and-pod-identity`](./lab-05-serviceaccounts-projected-tokens-and-pod-identity/README.md) | Dedicated `ServiceAccount` identities, `automountServiceAccountToken: false`, bound `serviceAccountToken` projected volumes with custom `audience` and `expirationSeconds` |
| [`lab-06-privilege-escalation-guardrails-and-rbac-auditing`](./lab-06-privilege-escalation-guardrails-and-rbac-auditing/README.md) | Preventing `bind`, `escalate`, and `impersonate` abuse, removing wildcard (`*`) rules, auditing effective permissions with `kubectl auth can-i --list`                     |
| [`lab-07-networkpolicies-and-zero-trust-isolation`](./lab-07-networkpolicies-and-zero-trust-isolation/README.md)                   | Default-deny ingress and egress `NetworkPolicy` (`networking.k8s.io/v1`), `podSelector` and `namespaceSelector` allow rules, preserving DNS (`UDP`/`TCP 53`)               |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`) and K3s's built-in `kube-router` network policy controller enabled for `lab-07-networkpolicies-and-zero-trust-isolation`.
- **Tools**: `bash`, `openssl`, and standard Ubuntu utilities.
- **Kubeconfig safety**: Keep a backup copy of `/etc/rancher/k3s/k3s.yaml` before modifying contexts or user entries in `lab-01` and `lab-02`.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level certificate paths and bundled controllers differ:

| Host Item                     | Single-Node K3s                    | `kubeadm` Cluster                                |
| :---------------------------- | :--------------------------------- | :----------------------------------------------- |
| **Default kubeconfig**        | `/etc/rancher/k3s/k3s.yaml`        | `/etc/kubernetes/admin.conf`                     |
| **Cluster CA files**          | `/var/lib/rancher/k3s/server/tls/` | `/etc/kubernetes/pki/`                           |
| **Node `systemd` unit**       | `journalctl -u k3s`                | `journalctl -u kubelet`                          |
| **Control-plane components**  | Bundled inside `k3s.service`       | Static Pods in `kube-system`                     |
| **NetworkPolicy enforcement** | `kube-router` bundled in K3s       | Provided by installed CNI (e.g., Calico, Cilium) |
| **Service restart**           | `sudo systemctl restart k3s`       | `sudo systemctl restart kubelet`                 |

## Running Any Lab

```bash
cd 06-kubernetes/06-authentication-and-rbac/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
