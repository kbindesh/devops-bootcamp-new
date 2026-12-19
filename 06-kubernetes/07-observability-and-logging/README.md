# Module 07: Observability and Logging

## Module Details

- **Module**: `06-kubernetes/07-observability-and-logging`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (with default `metrics-server` in `kube-system`)
- **Namespaces**: `obs-lab`, `logs-lab`, `ship-lab`, `prom-lab`, `otel-lab`

## Module Description

This module builds hands-on Kubernetes observability across all three telemetry pillars—**metrics**, **logs**, and **distributed traces**—sized for a single-node K3s cluster on Ubuntu 24.04 EC2. Each lab includes working manifests, a broken challenge manifest, a reference fix under `solutions/`, and a challenge-only `lab-verify.sh` script.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/
├── README.md
├── lab-01-probes-metrics-server-and-resource-pressure/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-02-container-logs-previous-and-node-journald/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-03-structured-logs-rotation-and-sidecar-shipping/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
├── lab-04-prometheus-scraping-servicemonitors-and-alerts/
│   ├── README.md
│   ├── lab-verify.sh
│   ├── manifests/
│   └── solutions/
└── lab-05-opentelemetry-collector-otlp-and-trace-propagation/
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

   | lab-01 (obs-lab)                  |
   | Probes, metrics-server & OOMKill  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-02 (logs-lab)                 |
   | Container logs, --previous & k3s  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-03 (ship-lab)                 |
   | JSON logs, rotation & sidecar     |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-04 (prom-lab)                 |
   | Prometheus, ServiceMonitor, alert |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | lab-05 (otel-lab)                 |
   | OTel Collector, OTLP & traces     |
   +-----------------------------------+
```

## Lab Index

| Lab                                                                                                                                  | Namespace  | Pillar              | Core Topics                                                                                                     |
| :----------------------------------------------------------------------------------------------------------------------------------- | :--------- | :------------------ | :-------------------------------------------------------------------------------------------------------------- |
| [`lab-01-probes-metrics-server-and-resource-pressure`](./lab-01-probes-metrics-server-and-resource-pressure/README.md)               | `obs-lab`  | Metrics & Health    | `startupProbe`, `readinessProbe`, `livenessProbe`, `kubectl top`, `OOMKilled` (`Exit Code 137`), CPU throttling |
| [`lab-02-container-logs-previous-and-node-journald`](./lab-02-container-logs-previous-and-node-journald/README.md)                   | `logs-lab` | Logs & Triage       | Multi-container `stdout`/`stderr`, `kubectl logs --previous`, `journalctl -u k3s`, `/var/log/pods/`             |
| [`lab-03-structured-logs-rotation-and-sidecar-shipping`](./lab-03-structured-logs-rotation-and-sidecar-shipping/README.md)           | `ship-lab` | Log Pipeline        | JSON structured logs, kubelet and file rotation, bounded `emptyDir.sizeLimit`, sidecar log shipping             |
| [`lab-04-prometheus-scraping-servicemonitors-and-alerts`](./lab-04-prometheus-scraping-servicemonitors-and-alerts/README.md)         | `prom-lab` | Metrics & Alerting  | Prometheus endpoint discovery, `ServiceMonitor`, `PrometheusRule`, `/api/v1/targets`, `/api/v1/alerts`          |
| [`lab-05-opentelemetry-collector-otlp-and-trace-propagation`](./lab-05-opentelemetry-collector-otlp-and-trace-propagation/README.md) | `otel-lab` | Distributed Tracing | `otelcol-contrib` pipeline, OTLP/HTTP (`4318` `/v1/traces`) vs gRPC (`4317`), W3C `traceparent` propagation     |

## Prerequisites

- **Cluster**: Single-node K3s on Ubuntu 24.04 EC2 with `kubectl` configured (`export KUBECONFIG=/etc/rancher/k3s/k3s.yaml`).
- **Host utilities**: `bash`, `python3`, `journalctl`, and `sudo` access for inspecting node-level K3s logs in `lab-02`.
- **Resource headroom**: Clean up each lab namespace before starting the next one so memory stays comfortable on a small single-node EC2 instance.

## K3s vs `kubeadm` Host Differences

All YAML manifests, `kubectl` commands, `/var/log/pods/` paths, and `lab-verify.sh` checks run unchanged on both K3s and `kubeadm`. Only host-level paths differ:

| Host Item                   | Single-Node K3s                                  | `kubeadm` Cluster                                |
| :-------------------------- | :----------------------------------------------- | :----------------------------------------------- |
| **Default kubeconfig**      | `/etc/rancher/k3s/k3s.yaml`                      | `/etc/kubernetes/admin.conf`                     |
| **Node `systemd` unit**     | `journalctl -u k3s`                              | `journalctl -u kubelet`                          |
| **Control-plane logs**      | Inside `journalctl -u k3s`                       | Static Pods in `kube-system`                     |
| **Kubelet rotation config** | `kubelet-arg:` in `/etc/rancher/k3s/config.yaml` | CamelCase keys in `/var/lib/kubelet/config.yaml` |
| **Service restart**         | `sudo systemctl restart k3s`                     | `sudo systemctl restart kubelet`                 |
| **Metrics Server**          | Bundled in `kube-system`                         | Installed separately                             |

## Running Any Lab

```bash
cd 06-kubernetes/07-observability-and-logging/<lab-directory>
chmod +x lab-verify.sh
# Follow the lab README.md, apply manifests/, fix the broken challenge, then run:
./lab-verify.sh
```
