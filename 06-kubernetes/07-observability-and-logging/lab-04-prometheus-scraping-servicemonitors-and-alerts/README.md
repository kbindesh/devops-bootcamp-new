# Lab 04: Prometheus Scraping, ServiceMonitors, and Alert Rules

## Lab Details

- **Module**: `06-kubernetes/07-observability-and-logging/lab-04-prometheus-scraping-servicemonitors-and-alerts`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (lightweight Prometheus + `https://coreos.com` CRDs)
- **Namespace**: `prom-lab`

## Lab Description

This hands-on lab covers exposing Prometheus exposition metrics (`/metrics`), scraping Kubernetes Services via **Prometheus Kubernetes service discovery (`kubernetes_sd_configs`)**, authoring **`ServiceMonitor`** and **`PrometheusRule`** custom resources (`https://coreos.com`), and evaluating firing alerts against the Prometheus HTTP API (`/api/v1/targets` and `/api/v1/alerts`). You finish by diagnosing and repairing a broken target whose Service port name and `ServiceMonitor` selector mismatch, preventing Prometheus from scraping it and resolving its alert rule.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/lab-04-prometheus-scraping-servicemonitors-and-alerts/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace-and-crds.yaml
│   ├── 02-prometheus-lite.yaml
│   ├── 03-metrics-app-and-servicemonitor.yaml
│   └── 04-broken-alerting-target.yaml
└── solutions/
    └── alerting-target-fixed.yaml
```

## Lab Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | 1. Apply manifests/01..02         |
   |    - prom-lab namespace & CRDs    |
   |    - RBAC + lightweight Prometheus|
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 2. Apply manifests/03             |
   |    - demo-metrics app (/metrics)  |
   |    - ServiceMonitor & alert rule  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 3. Apply manifests/04 (BROKEN)    |
   |    checkout-metrics port/label    |
   |    mismatch blocks scrape         |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 4. Fix Service, ServiceMonitor &  |
   |    PrometheusRule (solutions/)    |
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
- **Memory headroom**: About `160Mi` free RAM on the EC2 node for the lightweight `prom/prometheus` Pod and sample Python metric exporters.
- **Tools**: `kubectl`, `bash`, and `python3` (preinstalled on Ubuntu 24.04).

> **K3s vs `kubeadm` note**: All manifests, RBAC rules, CRDs, and Prometheus API queries work identically on `kubeadm`. If you already installed `kube-prometheus-stack` via Helm, skip applying the CRDs in `01-namespace-and-crds.yaml` or apply only the `Namespace` object so existing CRD versions remain untouched.

## Step 1: Install Namespace, CRDs, and Lightweight Prometheus

Apply the namespace, minimal `ServiceMonitor` / `PrometheusRule` CRDs, and Prometheus deployment:

```bash
kubectl apply -f manifests/01-namespace-and-crds.yaml
kubectl apply -f manifests/02-prometheus-lite.yaml
kubectl rollout status deployment/prometheus -n prom-lab
```

## Step 2: Deploy Sample Metrics Workload and ServiceMonitor

Apply the working `demo-metrics` workload, `Service`, `ServiceMonitor`, and `PrometheusRule`:

```bash
kubectl apply -f manifests/03-metrics-app-and-servicemonitor.yaml
sleep 10
kubectl get servicemonitor,prometheusrule -n prom-lab
```

Query active scrape targets and loaded alert rules through the K3s API server Service proxy:

```bash
kubectl get --raw "/api/v1/namespaces/prom-lab/services/prometheus:9090/proxy/api/v1/targets" \
  | python3 -c 'import sys, json; [print(t["labels"].get("service"), t["health"], t["scrapeUrl"]) for t in json.load(sys.stdin)["data"]["activeTargets"]]'
```

Notice how endpoint discovery works:

- **`prometheus.io/scrape: "true"`** annotations let the lightweight Prometheus instance discover Service endpoints automatically via `role: endpoints`.
- **`ServiceMonitor`** declares the target `selector.matchLabels` and named Service port (`endpoints[].port`) consumed by Prometheus Operator.
- **`PrometheusRule`** holds PromQL alerting expressions evaluated on each `evaluation_interval` (`10s`).

## Step 3: Deploy the Broken Alerting Target Lab

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/04-broken-alerting-target.yaml
sleep 12
kubectl get svc,servicemonitor,prometheusrule -n prom-lab
```

Inspect why `checkout-metrics` is missing from Prometheus targets and its `ServiceMonitor` fails to bind:

1. Service `checkout-metrics` has `prometheus.io/scrape: "false"` and names port `8080` `wrong-port` instead of `metrics`.
2. `ServiceMonitor/checkout-metrics` selects `release: wrong` instead of `app: checkout-metrics` and references port `wrong-port` instead of `metrics`.
3. `PrometheusRule/checkout-alerts` references the misspelled metric `checkout_error_ratio_broken > 0.05` instead of `checkout_error_ratio > 0.05`.

## Step 4: Fix the Challenge Resources

Update `Service/checkout-metrics`, `ServiceMonitor/checkout-metrics`, and `PrometheusRule/checkout-alerts` in namespace `prom-lab` (or apply `solutions/alerting-target-fixed.yaml`) so that:

- `Service/checkout-metrics` sets annotation `prometheus.io/scrape: "true"`, `prometheus.io/path: "/metrics"`, `prometheus.io/port: "8080"`, and names port `8080` `metrics`.
- `ServiceMonitor/checkout-metrics` selects `app: checkout-metrics` and scrapes endpoint port `metrics` at path `/metrics`.
- `PrometheusRule/checkout-alerts` evaluates `checkout_error_ratio > 0.05`.

```bash
kubectl apply -f solutions/alerting-target-fixed.yaml
sleep 12
kubectl get --raw "/api/v1/namespaces/prom-lab/services/prometheus:9090/proxy/api/v1/targets" \
  | python3 -c 'import sys, json; [print(t["labels"].get("service"), t["health"]) for t in json.load(sys.stdin)["data"]["activeTargets"]]'
```

## Step 5: Verify the Challenge

Run the challenge-only verification script:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete -f manifests/04-broken-alerting-target.yaml --ignore-not-found
kubectl delete -f manifests/03-metrics-app-and-servicemonitor.yaml --ignore-not-found
kubectl delete -f manifests/02-prometheus-lite.yaml --ignore-not-found
kubectl delete -f manifests/01-namespace-and-crds.yaml --ignore-not-found
```
