# Module 08: Packaging with Helm

## Module Details

- **Module**: `06-kubernetes/08-packaging-with-helm`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` and built-in `helm-controller` in `kube-system`)
- **Namespaces**: `default`, `kube-system`, and lab-specific namespaces created in each lab directory

## Module Description

This module covers packaging, templating, validating, distributing, and reconciling Kubernetes applications with **Helm** on a single-node K3s cluster running on Ubuntu 24.04 EC2: scaffolding charts and managing release lifecycles, writing Go templates and Sprig helpers, enforcing multi-environment values with JSON Schema, wiring subcharts and lifecycle hooks, pushing OCI chart artifacts with safe rollbacks, and running declarative **GitOps reconciliation and drift self-healing**. Each lab includes working manifests/charts, a broken challenge, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/08-packaging-with-helm/
├── README.md
├── lab-01-helm-basics-charts-and-releases/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-go-templates-helpers-and-control-flow/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-03-multi-environment-values-and-schema-validation/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-04-chart-dependencies-library-charts-and-hooks/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-05-oci-packaging-rollbacks-and-release-secrets/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-06-gitops-reconciliation-and-drift-healing/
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
   | Chart layout, lint & releases     |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02                            |
   | Go templates, _helpers & checksum |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03                            |
   | Multi-env values & JSON Schema    |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-04                            |
   | Subcharts, library charts & hooks |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-05                            |
   | OCI registry, secrets & rollbacks |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-06                            |
   | GitOps reconcile & drift healing  |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                                                          | Core Topics                                                                                                                                                                              |
| :--------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`lab-01-helm-basics-charts-and-releases`](./lab-01-helm-basics-charts-and-releases/README.md)                               | Installing `helm`, `Chart.yaml` and `values.yaml` layout, `helm template`, `helm lint`, `helm install`, `helm list`, `helm status`, and `helm uninstall`                                 |
| [`lab-02-go-templates-helpers-and-control-flow`](./lab-02-go-templates-helpers-and-control-flow/README.md)                   | Named templates in `_helpers.tpl` (`define` / `include`), whitespace trimming, `if`/`else`/`range`/`with`, `toYaml` + `nindent`, and `sha256sum` config checksum rollouts                |
| [`lab-03-multi-environment-values-and-schema-validation`](./lab-03-multi-environment-values-and-schema-validation/README.md) | Layering `values.yaml`, `values-dev.yaml`, and `values-prod.yaml` (`-f` vs `--set`), `values.schema.json` validation, and `required` / `fail` guards                                     |
| [`lab-04-chart-dependencies-library-charts-and-hooks`](./lab-04-chart-dependencies-library-charts-and-hooks/README.md)       | Local `file://` subcharts and `library` charts (`helm dependency build`), `global` values, `pre-install` / `pre-upgrade` / `post-upgrade` hooks, delete policies, and `helm test`        |
| [`lab-05-oci-packaging-rollbacks-and-release-secrets`](./lab-05-oci-packaging-rollbacks-and-release-secrets/README.md)       | `helm package`, pushing and pulling charts with an in-cluster OCI registry (`oci://`), inspecting `owner=helm` release `Secret` objects, `helm history`, `helm rollback`, and `--atomic` |
| [`lab-06-gitops-reconciliation-and-drift-healing`](./lab-06-gitops-reconciliation-and-drift-healing/README.md)               | Declarative Helm release reconciliation, automated drift detection, and self-healing manual `kubectl scale` / `kubectl patch` drift back to desired state                                |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`).
- **Tools**: `helm` (v3), `bash`, `curl`, and standard Ubuntu utilities.
- **Cleanup**: Uninstall releases and delete each lab namespace before moving to the next lab so temporary OCI registries or controllers stay within single-node EC2 memory limits.

## K3s vs `kubeadm` Host Differences

All Helm charts, Go templates, `helm` CLI commands, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level paths and bundled controllers differ:

| Host Item                    | Single-Node K3s                                                  | `kubeadm` Cluster                                                  |
| :--------------------------- | :--------------------------------------------------------------- | :----------------------------------------------------------------- |
| **Default kubeconfig**       | `/etc/rancher/k3s/k3s.yaml`                                      | `/etc/kubernetes/admin.conf`                                       |
| **Node `systemd` unit**      | `journalctl -u k3s`                                              | `journalctl -u kubelet`                                            |
| **Control-plane components** | Bundled inside `k3s.service`                                     | Static Pods in `kube-system`                                       |
| **Built-in Helm controller** | `helm-controller` (`helm.cattle.io/v1`) bundled in `kube-system` | Not bundled (install Flux `helm-controller` or Argo CD separately) |
| **Service restart**          | `sudo systemctl restart k3s`                                     | `sudo systemctl restart kubelet`                                   |
| **Metrics Server**           | Bundled in `kube-system`                                         | Installed separately                                               |

## Running Any Lab

```bash
cd 06-kubernetes/08-packaging-with-helm/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
