# Lab 02: StatefulSets, Headless Services, and Per-Pod Persistent Storage

> **Module:** `06-kubernetes/05-storage-and-statefulsets/lab-02-statefulsets-and-headless-services`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `lab-stateful`

## Lab Description

In this hands-on lab, you move from a single-replica `Deployment` sharing one PVC to a `StatefulSet` that gives every replica its own ordinal name, DNS record, and dynamically provisioned volume on single-node K3s (Ubuntu 24.04 EC2). You first run working manifests demonstrating a headless `Service` (`clusterIP: None`), `volumeClaimTemplates` backed by `local-path`, ordered Pod creation (`0`, then `1`), and PVC retention across scale-down. Finally, you diagnose and fix a broken `StatefulSet` and headless `Service` challenge and validate only the challenge resources with `lab-verify.sh`.

## Concepts Overview

Unlike a `Deployment`—where Pods share one PVC or use ephemeral volumes and get random hash suffixes—a `StatefulSet` maintains sticky identity per replica:

| Feature                     | `Deployment`                       | `StatefulSet`                                                                 |
| :-------------------------- | :--------------------------------- | :---------------------------------------------------------------------------- |
| **Pod naming**              | Random suffix (`app-7d9f8b-x2k9p`) | Sticky ordinal (`kv-0`, `kv-1`)                                               |
| **DNS record**              | Service VIP only                   | Per-Pod A record via headless `Service` (`clusterIP: None`)                   |
| **Storage**                 | Shared PVC across replicas         | Dedicated PVC per ordinal via `volumeClaimTemplates`                          |
| **Scaling & shutdown**      | Parallel                           | Ordered (`0 -> 1` on start, `1 -> 0` on stop)                                 |
| **Scale-down PVC behavior** | PVC stays bound                    | PVCs remain intact unless `persistentVolumeClaimRetentionPolicy` deletes them |

> **EC2 Note:** Each replica's PVC created from `volumeClaimTemplates` uses K3s's `local-path` provisioner, creating a separate subdirectory under `/var/lib/rancher/k3s/storage/` on the EC2 root disk rather than provisioning AWS EBS volumes.

## Architecture

```text
[Headless Service: kv-headless (clusterIP: None, port: 8080)]
  |
  +--> DNS: kv-0.kv-headless.lab-stateful.svc.cluster.local

  |      |
  |      v
  |    [Pod: kv-0] ---> [/data] ---> [PVC: data-kv-0 (256Mi, RWO, local-path)]

  |                                        |
  |                                        v
  |                                  [/var/lib/rancher/k3s/storage/pvc-<uid-0>]
  |
  +--> DNS: kv-1.kv-headless.lab-stateful.svc.cluster.local
         |
         v
       [Pod: kv-1] ---> [/data] ---> [PVC: data-kv-1 (256Mi, RWO, local-path)]
                                           |
                                           v
                                     [/var/lib/rancher/k3s/storage/pvc-<uid-1>]

[Challenge Headless Service: ledger-headless (clusterIP: None, port: 8080)]
  |
  +--> DNS: ledger-{0,1}.ledger-headless.lab-stateful.svc.cluster.local
         |
         v
       [StatefulSet: ledger (replicas: 2)] ---> [PVC: ledger-data-ledger-{0,1}]
```

### How the Diagram Flows

- **Headless Service DNS path (`kv-headless`):** Setting `clusterIP: None` tells kube-proxy not to allocate a virtual IP. Instead, K3s CoreDNS publishes individual `A` records for each Ready Pod in the format `<pod-name>.<service-name>.<namespace>.svc.cluster.local`.
- **Per-ordinal storage path (`kv-0`, `kv-1`):** `volumeClaimTemplates` generates one PVC per ordinal (`data-kv-0` and `data-kv-1`). With `local-path` (`WaitForFirstConsumer`), `kv-0` schedules and binds `data-kv-0` before K3s creates `kv-1`.
- **Challenge path (`ledger` + `ledger-headless`):** Mirrors the same production pattern with non-root security settings (`runAsNonRoot: true`, `runAsUser: 1000`, `fsGroup: 2000`, `RuntimeDefault` seccomp) and two replicas writing their own hostname to `/var/lib/ledger/node.id`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/05-storage-and-statefulsets/lab-02-statefulsets-and-headless-services/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-headless-service.yaml
│   ├── 03-demo-statefulset.yaml
│   └── 04-broken-ledger-sts.yaml
└── solutions/
    └── ledger-sts.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
kubectl get storageclass
```

## Guided Explanations & Demos

### 1. Namespace Isolation (`manifests/01-namespace.yaml`)

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl get namespace lab-stateful
```

### 2. Headless Service (`manifests/02-headless-service.yaml`)

A `StatefulSet` requires a governing headless `Service` (`clusterIP: None`) whose `metadata.name` matches `spec.serviceName` on the `StatefulSet`:

```bash
kubectl apply -f manifests/02-headless-service.yaml
kubectl get svc kv-headless -n lab-stateful
```

`CLUSTER-IP` prints as `None`.

### 3. StatefulSet with `volumeClaimTemplates` (`manifests/03-demo-statefulset.yaml`)

Apply `kv` (`replicas: 2`) and watch ordinal startup (`kv-0` reaches `Running` before `kv-1` is created):

```bash
kubectl apply -f manifests/03-demo-statefulset.yaml
kubectl rollout status statefulset/kv -n lab-stateful --timeout=120s
kubectl get pods,pvc -n lab-stateful
```

Verify per-Pod data and CoreDNS resolution:

```bash
kubectl exec -n lab-stateful kv-0 -- cat /data/identity.txt
kubectl exec -n lab-stateful kv-1 -- cat /data/identity.txt
kubectl exec -n lab-stateful kv-0 -- nslookup kv-1.kv-headless.lab-stateful.svc.cluster.local
```

Scale down to `1` replica and confirm `data-kv-1` is preserved:

```bash
kubectl scale statefulset kv -n lab-stateful --replicas=1
kubectl get pods,pvc -n lab-stateful
```

`kv-1` terminates, while `data-kv-1` remains `Bound` so scaling back up reattaches the same data.

## Broken Lab Challenge: Fix `ledger` StatefulSet (`manifests/04-broken-ledger-sts.yaml`)

Deploy the broken challenge manifest:

```bash
kubectl apply -f manifests/04-broken-ledger-sts.yaml
kubectl get svc,sts,pods,pvc -n lab-stateful
```

Inspect the service, StatefulSet, and Pod events (`kubectl describe sts ledger -n lab-stateful`), then fix `manifests/04-broken-ledger-sts.yaml` so that:

1. Service `ledger-headless` in `lab-stateful` is headless (`clusterIP: None`), selects `app: ledger`, and exposes port `8080`.
2. StatefulSet `ledger` sets `serviceName: ledger-headless`, `replicas: 2`, and `selector.matchLabels.app: ledger`.
3. `volumeClaimTemplates` defines template `ledger-data` requesting `256Mi` with `ReadWriteOnce` and `storageClassName: local-path`, mounted at `/var/lib/ledger`.
4. The Pod template enforces non-root security (`runAsNonRoot: true`, `runAsUser: 1000`, `fsGroup: 2000`, `seccompProfile.type: RuntimeDefault`), drops `ALL` capabilities, sets `allowPrivilegeEscalation: false`, and writes `$(hostname)` into `/var/lib/ledger/node.id` on startup.

> **Tip:** Fields under `spec.volumeClaimTemplates` and `spec.serviceName` are immutable on an existing `StatefulSet`. After editing `manifests/04-broken-ledger-sts.yaml`, run `kubectl delete sts ledger -n lab-stateful --cascade=orphan` (or delete and reapply the manifest) before applying the fixed file. Compare against `solutions/ledger-sts.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete namespace lab-stateful
```
