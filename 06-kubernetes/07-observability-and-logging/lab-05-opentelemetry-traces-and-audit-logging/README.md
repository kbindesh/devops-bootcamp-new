# Lab 05: OpenTelemetry Collector, OTLP Ingestion, and Trace Propagation

## Lab Details

- **Module**: `06-kubernetes/07-observability-and-logging/lab-05-opentelemetry-collector-otlp-and-trace-propagation`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (lightweight `otelcol-contrib` Deployment using OTLP/HTTP + `debug` exporter)
- **Namespace**: `otel-lab`

## Lab Description

This hands-on lab covers running a lightweight **OpenTelemetry Collector** pipeline (`receivers` -> `processors` -> `exporters`), ingesting **OTLP/HTTP JSON traces** on port `4318` (`/v1/traces`), and propagating W3C **`traceparent`** headers (`00-<trace_id>-<span_id>-01`) across a two-service call chain (`frontend` -> `backend`) so both spans share a single `traceId`. You finish by diagnosing and repairing a broken service that sends spans to the wrong OTLP port and path and drops the incoming `traceparent` header on downstream calls.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/lab-05-opentelemetry-collector-otlp-and-trace-propagation/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-otel-collector.yaml
│   ├── 03-trace-chain-demo.yaml
│   └── 04-broken-otlp-client.yaml
└── solutions/
    └── otlp-client-fixed.yaml
```

## Lab Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | 1. Apply manifests/01..02         |
   |    - otel-lab namespace           |
   |    - otel-collector (4317 / 4318) |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 2. Apply manifests/03             |
   |    - backend + frontend chain     |
   |    - shared W3C traceparent ID    |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 3. Apply manifests/04 (BROKEN)    |
   |    orders-edge uses port 4317 for |
   |    HTTP & drops traceparent       |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 4. Fix OTLP_TRACES_URL & header   |
   |    forwarding (solutions/)        |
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
- **Memory headroom**: About `140Mi` free RAM on the EC2 node for `otel/opentelemetry-collector-contrib` and the lightweight Python trace emitters.
- **Tools**: `kubectl`, `bash`, and `python3` (preinstalled on Ubuntu 24.04).

> **K3s vs `kubeadm` note**: Every manifest, Service DNS name (`otel-collector.otel-lab.svc.cluster.local`), OTLP port (`4317` gRPC / `4318` HTTP), and `kubectl logs` check behaves identically on K3s and `kubeadm`.

## Step 1: Deploy Namespace and Lightweight OpenTelemetry Collector

Apply the namespace and the single-replica `otel-collector` Deployment configured with an `otlp` receiver (`grpc` on `4317`, `http` on `4318`), `batch` processor, and `debug` exporter (`verbosity: detailed`):

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-otel-collector.yaml
kubectl rollout status deployment/otel-collector -n otel-lab
```

## Step 2: Run the Working W3C `traceparent` Chain

Apply the `backend` and `frontend` Services and Deployments. Every 5 seconds, `frontend` starts a root trace, sends `traceparent: 00-<trace_id>-<span_id>-01` to `http://backend:8080/work`, and both services export OTLP/HTTP JSON spans to `http://otel-collector:4318/v1/traces`:

```bash
kubectl apply -f manifests/03-trace-chain-demo.yaml
sleep 10
kubectl logs deployment/otel-collector -n otel-lab --tail=40
```

Look for `Trace ID` entries in the collector output: both `frontend-demo` (`GET /checkout`) and `backend-demo` (`GET /work`) report the exact same 32-hex-character `Trace ID`, with `backend-demo` listing `frontend-demo`'s `Span ID` as its `Parent ID`.

## Step 3: Deploy the Broken OTLP Client Lab

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/04-broken-otlp-client.yaml
sleep 10
kubectl logs deployment/orders-edge -n otel-lab --tail=15
```

Inspect why `orders-edge` fails to export connected distributed traces:

1. `OTLP_TRACES_URL` is set to `http://otel-collector:4317/wrong-path` — port `4317` serves OTLP/gRPC rather than OTLP/HTTP (`4318`), and OTLP/HTTP traces require `/v1/traces`.
2. `PROPAGATE_TRACEPARENT` is set to `"false"`, so `orders-edge` calls `http://backend:8080/work` without forwarding the `traceparent` header, splitting downstream work into an unrelated trace ID.

## Step 4: Fix the Challenge Deployment

Update Deployment `orders-edge` in namespace `otel-lab` (either with `kubectl edit deployment orders-edge -n otel-lab` or by applying `solutions/otlp-client-fixed.yaml`) so that:

- `OTLP_TRACES_URL` is `http://otel-collector:4318/v1/traces`.
- `PROPAGATE_TRACEPARENT` is `"true"`.
- `orders-edge` exports spans with `service.name=orders-edge` and propagates the same `trace_id` to `backend`.

```bash
kubectl apply -f solutions/otlp-client-fixed.yaml
kubectl rollout status deployment/orders-edge -n otel-lab
sleep 10
kubectl logs deployment/otel-collector -n otel-lab --tail=40 | grep -E "orders-edge|Trace ID|Parent ID"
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
