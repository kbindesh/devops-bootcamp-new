# Lab 01: Kubernetes Volumes, PersistentVolumes (PV), and PersistentVolumeClaims (PVC)

> **Module:** `06-kubernetes/05-storage-and-statefulsets/lab-01-volumes-and-pv-pvc`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `lab-storage`

## Lab Description

In this hands-on lab, you learn how Kubernetes separates storage lifecycles from container and Pod lifecycles on a single-node K3s cluster running on Ubuntu 24.04 EC2. You start with working manifests that demonstrate Pod-scoped scratch storage (`emptyDir`), static `PersistentVolume` / `PersistentVolumeClaim` binding with the `Retain` reclaim policy, and defining a custom `StorageClass` (`local-path-retain`) on top of K3s's built-in provisioner. Finally, you troubleshoot and fix a broken Deployment and PVC manifest that uses K3s's built-in `local-path` dynamic provisioner, and validate the finished cluster state with `lab-verify.sh`.

## Concepts Overview

Container filesystems disappear whenever a container restarts or a Pod is replaced. Kubernetes handles ephemeral and durable storage with three patterns:

| Pattern                            | Lifecycle                                    | Binding Behavior                                   | Production Use Case                                |
| :--------------------------------- | :------------------------------------------- | :------------------------------------------------- | :------------------------------------------------- |
| **`emptyDir`**                     | Lives and dies with the Pod                  | Inline in the Pod spec                             | Scratch space, temp buffers, sidecar file sharing  |
| **Static `PV` + `PVC`**            | Outlives Pods and PVCs (`Retain`)            | Explicit `storageClassName: ""` and `volumeName`   | Pre-provisioned disks or existing host directories |
| **Dynamic `PVC` (`StorageClass`)** | Provisioned on demand (`Delete` or `Retain`) | `WaitForFirstConsumer` via `rancher.io/local-path` | Stateful apps needing automated volume creation    |

> **EC2 Note:** K3s's built-in `rancher.io/local-path` provisioner creates a subdirectory on your Ubuntu 24.04 EC2 instance's root disk (`/var/lib/rancher/k3s/storage/` by default, or `parameters.nodePath` on a custom `StorageClass`). It does **not** provision a new AWS EBS volume.

## Architecture

```text
[Pod: audit-pod]
  |
  +--> [/var/log/audit] ---> [PVC: audit-pvc (500Mi, RWO, SC: "")]

  |                                |
  |                                v
  |                          [PV: audit-pv (1Gi, Reclaim: Retain)]

  |                                |
  |                                v
  |                          [/var/lib/k8s-lab/audit-logs] (persists)
  |
  +--> [/tmp/scratch] -----> [Volume: scratch-vol (emptyDir, 64Mi)]
                                   |
                                   v
                             [Kubelet Pod Dir] (wiped on Pod delete)

[Custom StorageClass: local-path-retain] (non-default, Reclaim: Retain)
  |
  +--> [rancher.io/local-path] --> [/var/lib/k8s-lab/dynamic-retain/pvc-<uid>]

[Deployment: stateful-web (Recreate)]
  |
  v
[Pod: stateful-web-*]
  |
  +--> [/data] ------------> [PVC: dynamic-data-pvc (1Gi, RWO, SC: local-path)]
                                   |
                                   v
                             [StorageClass: local-path (WaitForFirstConsumer)]
                                   |
                                   v
                             [Dynamic PV: pvc-<uid> (created on schedule)]
                                   |
                                   v
                             [/var/lib/rancher/k3s/storage/pvc-<uid>] (persists)
```

### How the Diagram Flows

- **Static PV/PVC path (`audit-pod` -> `/var/log/audit`):** The Pod mounts `audit-pvc`, which sets `storageClassName: ""` and binds directly to the pre-created `audit-pv`. Because `audit-pv` points to `/var/lib/k8s-lab/audit-logs` with `Retain`, files survive Pod replacement and even PVC deletion.
- **Ephemeral `emptyDir` path (`audit-pod` -> `/tmp/scratch`):** The same Pod mounts `scratch-vol` as an `emptyDir` capped at `64Mi`. Kubelet creates this directory when the Pod starts and deletes it as soon as the Pod is removed.
- **Custom `StorageClass` (`local-path-retain`):** Reuses K3s's built-in `rancher.io/local-path` provisioner while keeping `local-path` as the cluster default (`storageclass.kubernetes.io/is-default-class: "false"`). Any PVC targeting `local-path-retain` gets a dynamically created `pvc-<uid>` folder under `/var/lib/k8s-lab/dynamic-retain` with `reclaimPolicy: Retain` instead of the default `Delete`.
- **Dynamic provisioning path (`stateful-web` -> `/data`):** The Deployment uses `strategy.type: Recreate` so rollouts release the `ReadWriteOnce` mount before starting a replacement Pod. Its claim `dynamic-data-pvc` requests `local-path`; because `local-path` uses `WaitForFirstConsumer`, K3s waits until the Pod schedules on the node, then automatically creates a `pvc-<uid>` PV backed by `/var/lib/rancher/k3s/storage/pvc-<uid>` on the EC2 root disk.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/05-storage-and-statefulsets/lab-01-volumes-and-pv-pvc/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-static-pv-pvc.yaml
│   ├── 03-static-writer-pod.yaml
│   ├── 04-custom-storageclass.yaml
│   └── 05-broken-dynamic-app.yaml
└── solutions/
    └── dynamic-app.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

1. Point `kubectl` at K3s and verify the node and `local-path` StorageClass:

   ```bash
   export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
   kubectl get nodes
   kubectl get storageclass
   ```

2. Create the host directories for the static PV and custom `StorageClass` with group write permissions matching `fsGroup: 2000`:

   ```bash
   sudo mkdir -p /var/lib/k8s-lab/audit-logs /var/lib/k8s-lab/dynamic-retain
   sudo chown root:2000 /var/lib/k8s-lab/audit-logs /var/lib/k8s-lab/dynamic-retain
   sudo chmod 2775 /var/lib/k8s-lab/audit-logs /var/lib/k8s-lab/dynamic-retain
   ```

## Guided Explanations & Demos

### 1. Namespace Isolation (`manifests/01-namespace.yaml`)

Create `lab-storage` so all lab workloads and claims stay grouped together:

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl get namespace lab-storage
```

### 2. Static PV and PVC Binding (`manifests/02-static-pv-pvc.yaml`)

When binding a claim to a pre-created `PersistentVolume`, two settings prevent data loss and misbinding:

- `persistentVolumeReclaimPolicy: Retain` keeps underlying host data intact even if the PVC is deleted.
- `storageClassName: ""` on **both** the PV and PVC disables dynamic provisioning. Leaving `storageClassName` unset on a PVC makes K3s use the default `local-path` StorageClass instead of binding to `audit-pv`.

Apply and verify binding:

```bash
kubectl apply -f manifests/02-static-pv-pvc.yaml
kubectl get pv audit-pv
kubectl get pvc audit-pvc -n lab-storage
```

`audit-pvc` (`500Mi` request) binds directly to `audit-pv` (`1Gi` capacity) with status `Bound`.

### 3. Persistent Volume Alongside `emptyDir` (`manifests/03-static-writer-pod.yaml`)

`audit-pod` runs as non-root (`runAsUser: 1000`, `fsGroup: 2000`, `seccompProfile.type: RuntimeDefault`) and mounts two volumes:

- `audit-vol` (`audit-pvc`) at `/var/log/audit` for durable records (`persisted-ok`).
- `scratch-vol` (`emptyDir`, `sizeLimit: 64Mi`) at `/tmp/scratch` for Pod-scoped scratch data (`scratch-ok`).

Apply the Pod and check both files:

```bash
kubectl apply -f manifests/03-static-writer-pod.yaml
kubectl wait --for=condition=Ready pod/audit-pod -n lab-storage --timeout=60s
kubectl exec -n lab-storage audit-pod -- cat /var/log/audit/marker.txt
kubectl exec -n lab-storage audit-pod -- cat /tmp/scratch/cache.txt
```

Delete and recreate `audit-pod` to confirm `audit-pvc` retains data while `emptyDir` resets:

```bash
kubectl delete pod audit-pod -n lab-storage
kubectl apply -f manifests/03-static-writer-pod.yaml
kubectl wait --for=condition=Ready pod/audit-pod -n lab-storage --timeout=60s
kubectl exec -n lab-storage audit-pod -- cat /var/log/audit/marker.txt
cat /var/lib/k8s-lab/audit-logs/marker.txt
```

### 4. Custom `StorageClass` (`manifests/04-custom-storageclass.yaml`)

Define a non-default `StorageClass` (`local-path-retain`) that reuses `rancher.io/local-path` while overriding `reclaimPolicy` to `Retain` and directing dynamically provisioned folders to `/var/lib/k8s-lab/dynamic-retain`:

```bash
kubectl apply -f manifests/04-custom-storageclass.yaml
kubectl get storageclass
kubectl describe storageclass local-path-retain
```

Notice that `local-path` stays marked `(default)`, `allowVolumeExpansion` is `false` (because `rancher.io/local-path` does not support online resizing), and `provisioner`, `parameters`, `reclaimPolicy`, and `volumeBindingMode` are immutable after creation—to change them, delete and recreate the `StorageClass`.

## Broken Lab Challenge: Fix Dynamic Provisioning## Broken Lab Challenge: Fix Dynamic Provisioning (`manifests/05-broken-dynamic-app.yaml`)

Deploy the broken dynamic storage workload:

```bash
kubectl apply -f manifests/05-broken-dynamic-app.yaml
kubectl get pvc,pods -n lab-storage
```

`dynamic-data-pvc` stays stuck in `Pending` and Deployment `stateful-web` never becomes `Available`. Diagnose the issues using `kubectl describe pvc dynamic-data-pvc -n lab-storage` and `kubectl describe pod -l app=stateful-web -n lab-storage`, then fix `manifests/05-broken-dynamic-app.yaml` so that:

1. `dynamic-data-pvc` requests `1Gi` with `ReadWriteOnce` using K3s's valid StorageClass (`local-path`).
2. Deployment `stateful-web` (`replicas: 1`, label `app: stateful-web`) uses `strategy.type: Recreate` so rollouts release `ReadWriteOnce` mounts cleanly.
3. The container runs non-root (`runAsNonRoot: true`, `runAsUser: 1000`, `fsGroup: 2000`, `seccompProfile.type: RuntimeDefault`), drops all Linux capabilities, sets `allowPrivilegeEscalation: false`, mounts `dynamic-data-pvc` at `/data`, and writes `dynamic-ok` to `/data/status.txt`.

> **Tip:** Because `local-path` uses `WaitForFirstConsumer`, `dynamic-data-pvc` remains `Pending` until a valid Pod referencing it is scheduled. Compare against `solutions/dynamic-app.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete namespace lab-storage
kubectl delete pv audit-pv
kubectl delete storageclass local-path-retain
sudo rm -rf /var/lib/k8s-lab/audit-logs /var/lib/k8s-lab/dynamic-retain
```
