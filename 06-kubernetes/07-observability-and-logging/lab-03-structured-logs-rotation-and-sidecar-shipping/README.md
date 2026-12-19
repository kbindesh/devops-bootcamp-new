# Lab 03: Structured JSON Logs, Log Rotation, and Sidecar Shipping

## Lab Details

- **Module**: `06-kubernetes/07-observability-and-logging/lab-03-structured-logs-rotation-and-sidecar-shipping`
- **Cluster**: Single-node K3s cluster running on an Ubuntu 24.04 EC2 instance (default container log rotation managed via kubelet flags in `/etc/rancher/k3s/config.yaml`)
- **Namespace**: `ship-lab`

## Lab Description

This hands-on lab covers emitting machine-readable **JSON structured logs**, bounding disk usage on a single-node EC2 root volume through **kubelet and application-level log rotation**, and forwarding rotated file logs to `stdout` using a **sidecar log shipper** mounted over a size-bounded `emptyDir` volume. You finish by diagnosing and repairing a broken deployment whose sidecar reads from the wrong directory path and leaves its shared `emptyDir` volume unbounded.

## Directory Structure

```text
06-kubernetes/07-observability-and-logging/lab-03-structured-logs-rotation-and-sidecar-shipping/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-json-structured-app.yaml
│   ├── 03-rotated-sidecar-shipper.yaml
│   └── 04-broken-shipper-app.yaml
└── solutions/
    └── shipper-app-fixed.yaml
```

## Lab Flowchart

```text
  [ Ubuntu 24.04 EC2 - Single-Node K3s ]
                    |
                    v
   +-----------------------------------+

   | 1. Check kubelet log rotation     |
   |    containerLogMaxSize / MaxFiles |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 2. Apply manifests/01..03         |
   |    - ship-lab namespace           |
   |    - JSON structured stdout app   |
   |    - rotated file + sidecar ship  |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 3. Apply manifests/04 (BROKEN)    |
   |    shipper tails wrong path &     |
   |    emptyDir has no sizeLimit      |
   +-----------------------------------+
                    |
                    v
   +-----------------------------------+

   | 4. Align mountPath, tail path &   |
   |    sizeLimit (compare solutions/) |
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
- **Tools**: `kubectl`, `bash`, and standard Ubuntu utilities (`python3` is preinstalled on Ubuntu 24.04 for validating JSON lines).

## Step 1: Inspect Active Kubelet Container Log Rotation

Kubelet rotates container `stdout`/`stderr` files automatically (defaulting to `10Mi` per file and `5` retained files per container). Inspect the active kubelet settings on your single node:

```bash
NODE="\$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')"
kubectl get --raw "/api/v1/nodes/\${NODE}/proxy/configz" \
  | python3 -c 'import sys, json; c = json.load(sys.stdin)["kubeletconfig"]; print("containerLogMaxSize:", c.get("containerLogMaxSize")); print("containerLogMaxFiles:", c.get("containerLogMaxFiles"))'
```

> **K3s vs `kubeadm` note**: The `configz` query above is identical on both clusters. To customize rotation thresholds on Ubuntu 24.04:
>
> - **K3s**: Add `kubelet-arg:` entries (`"container-log-max-size=20Mi"`, `"container-log-max-files=3"`) in `/etc/rancher/k3s/config.yaml` and run `sudo systemctl restart k3s`.
> - **`kubeadm`**: Set camelCase keys (`containerLogMaxSize: 20Mi`, `containerLogMaxFiles: 3`) in `/var/lib/kubelet/config.yaml` and run `sudo systemctl restart kubelet`.

## Step 2: Apply Working JSON Logging and Rotated Sidecar Manifests

Apply the namespace, JSON structured logger, and file-rotating sidecar shipper:

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-json-structured-app.yaml
kubectl apply -f manifests/03-rotated-sidecar-shipper.yaml
```

Inspect structured JSON lines and confirm the writer rotates `app.log` into `app.log.1` while the sidecar ships JSON records to `stdout`:

```bash
kubectl get pods -n ship-lab
kubectl logs json-api -n ship-lab --tail=3
kubectl logs rotated-shipper -n ship-lab -c shipper --tail=5
kubectl exec rotated-shipper -n ship-lab -c app -- ls -lh /var/log/app
```

Notice how disk usage stays bounded at two layers:

- **Application rotation**: The writer caps `/var/log/app/app.log` at `4096` bytes and rotates older records to `app.log.1`, overwriting previous archives.
- **`emptyDir.sizeLimit`**: Setting `sizeLimit: 16Mi` lets kubelet evict a runaway Pod before it fills the single EC2 instance's root disk.

## Step 3: Deploy the Broken Sidecar-Shipping Lab

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/04-broken-shipper-app.yaml
sleep 8
kubectl get pods -n ship-lab -l app=shipper-app
kubectl logs -n ship-lab -l app=shipper-app -c shipper --tail=10
```

Inspect why `shipper-app` fails to ship logs safely:

1. The `app` container writes rotated JSON logs to `/var/log/service/events.log`, while the `shipper` sidecar mounts the shared volume at `/var/log/wrong-dir` and tails `/var/log/wrong-dir/events.log` — so zero application events reach `shipper` `stdout`.
2. The `log-buffer` `emptyDir` volume omits `sizeLimit`, leaving node disk usage unbounded on the single-node EC2 host.

## Step 4: Fix the Challenge Deployment

Update Deployment `shipper-app` in namespace `ship-lab` (either with `kubectl edit deployment shipper-app -n ship-lab` or by applying `solutions/shipper-app-fixed.yaml`) so that:

- Volume `log-buffer` defines `emptyDir.sizeLimit` (at least `1Mi`, for example `16Mi`).
- The `shipper` container mounts `log-buffer` at `/var/log/service` (`readOnly: true`) and tails `/var/log/service/events.log` with `tail -n +1 -F`.
- `kubectl logs -n ship-lab -l app=shipper-app -c shipper` streams valid JSON records containing `"service":"shipper-app"` and `"status":"shipped"`.

```bash
kubectl apply -f solutions/shipper-app-fixed.yaml
kubectl rollout status deployment/shipper-app -n ship-lab
kubectl logs -n ship-lab -l app=shipper-app -c shipper --tail=5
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
