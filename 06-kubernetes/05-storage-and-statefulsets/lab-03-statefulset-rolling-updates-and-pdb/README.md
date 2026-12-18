# Lab 03: StatefulSet Rolling Updates, Canary Partitions, OnDelete, and PodDisruptionBudgets

> **Module:** `06-kubernetes/05-storage-and-statefulsets/lab-03-statefulset-rolling-updates-and-pdb`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2), with optional 2nd K3s agent node for live `kubectl drain`  
> **Namespace:** `lab-rollout`

## Lab Description

In this hands-on lab, you practice day-2 StatefulSet administration on K3s (Ubuntu 24.04 EC2): reverse-ordinal `RollingUpdate` rollouts, canary updates using `spec.updateStrategy.rollingUpdate.partition`, manual replica recycling with `OnDelete`, and voluntary disruption protection with a `PodDisruptionBudget` (`PDB`). You test `PDB` blocking directly against the Kubernetes Eviction API on a single node (with an optional second EC2 agent node for live `kubectl drain`), then troubleshoot and fix a broken `StatefulSet` and `PDB` challenge verified by `lab-verify.sh`.

## Concepts Overview

StatefulSets update replicas in **reverse ordinal order** (`2 -> 1 -> 0`) and enforce **at-most-one** semantics: ordinal `N - 1` will not update until ordinal `N` is both `Running` and `Ready`.

| Control                   | Field                                            | Behavior                                                                                          | Production Use Case                                            |
| :------------------------ | :----------------------------------------------- | :------------------------------------------------------------------------------------------------ | :------------------------------------------------------------- |
| **Canary `partition`**    | `spec.updateStrategy.rollingUpdate.partition: 2` | Updates only ordinals `>= 2`; leaves `0` and `1` on the old revision                              | Soak-testing a database or broker upgrade on one replica first |
| **`OnDelete` strategy**   | `spec.updateStrategy.type: OnDelete`             | Controller does not restart Pods on template edit; updates apply only when you delete each Pod    | Quorum clusters needing manual leader step-down before restart |
| **`PodDisruptionBudget`** | `spec.minAvailable` / `spec.maxUnavailable`      | Blocks voluntary evictions (`kubectl drain`, cluster upgrades) once allowed disruptions reach `0` | Keeping quorum online during node maintenance                  |

> **Single-Node vs. 2-Node K3s:** `partition`, reverse-ordinal order, stuck-rollout recovery, and `OnDelete` behave identically on 1 node. A `PDB` also works identically in the API server: calling the Eviction subresource returns `429 Too Many Requests` when `disruptionsAllowed` is `0`. Adding a second EC2 agent node lets you see the same block during `kubectl drain`.

## Architecture

```text
[StatefulSet: cache (replicas: 3, partition: 2)]
  |
  +--> [cache-2] (ordinal >= 2) ---> Updated to APP_VERSION=v2 (Ready)
  +--> [cache-1] (ordinal <  2) ---> Stays on APP_VERSION=v1
  +--> [cache-0] (ordinal <  2) ---> Stays on APP_VERSION=v1
  |
  +--> [PDB: cache-pdb (minAvailable: 2)]
         |
         v
       [Eviction API] ---> Allows 1 eviction (3 -> 2), blocks next (HTTP 429)

[Challenge StatefulSet: quorum (replicas: 3, partition: 0, APP_VERSION=v2)]
  |
  +--> [quorum-2, quorum-1, quorum-0] ---> All Ready on APP_VERSION=v2
  +--> [PDB: quorum-pdb (minAvailable: 2, selector: app=quorum)]
         |
         v
       [disruptionsAllowed: 1] ---> Blocks eviction when healthy drops to 2
```

### How the Diagram Flows

- **Canary partition path (`cache`):** With `replicas: 3` and `partition: 2`, changing `APP_VERSION` from `v1` to `v2` replaces only `cache-2`. Both `cache-0` and `cache-1` keep serving `v1` until you lower `partition` to `1` and then `0`.
- **Voluntary disruption path (`cache-pdb`):** Selecting `app: cache` with `minAvailable: 2` across 3 Ready Pods sets `STATUS.DISRUPTIONS ALLOWED` to `1`. If one Pod is unavailable (or during a drain), `DISRUPTIONS ALLOWED` drops to `0` and the Eviction API rejects further voluntary evictions with HTTP `429`.
- **Challenge path (`quorum` + `quorum-pdb`):** Repairs a stalled rollout (`partition: 2` blocking `quorum-0` and `quorum-1` from reaching `v2`), fixes a broken `PDB` selector and `minAvailable: 3` deadlock (which sets `DISRUPTIONS ALLOWED` to `0` permanently), and enforces non-root Pod/container security settings.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/05-storage-and-statefulsets/lab-03-statefulset-rolling-updates-and-pdb/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-headless-service.yaml
│   ├── 03-demo-cache-sts.yaml
│   ├── 04-demo-cache-pdb.yaml
│   └── 05-broken-quorum-rollout.yaml
└── solutions/
    └── quorum-rollout.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

1. Verify your K3s server node:

   ```bash
   export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
   kubectl get nodes
   ```

2. _(Optional — add a 2nd Ubuntu 24.04 EC2 node for live `kubectl drain`)_:

   On the existing K3s server EC2 instance, print the node token and private IP:

   ```bash
   sudo cat /var/lib/rancher/k3s/server/node-token
   hostname -I | awk '{print $1}'
   ```

   On the second Ubuntu 24.04 EC2 instance (with TCP `6443` open from the agent to the server in the EC2 Security Group, plus UDP `8472` for Flannel VXLAN and TCP `10250` for kubelet), join it as an agent:

   ```bash
   curl -sfL https://k3s.io | K3S_URL="https://<SERVER_PRIVATE_IP>:6443" K3S_TOKEN="<NODE_TOKEN>" sh -
   ```

   Confirm both nodes report `Ready` from the server:

   ```bash
   kubectl get nodes
   ```

## Guided Explanations & Demos

### 1. Namespace and Headless Service (`manifests/01-namespace.yaml`, `manifests/02-headless-service.yaml`)

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-headless-service.yaml
kubectl get svc cache-headless -n lab-rollout
```

### 2. Canary Partition Rollout (`manifests/03-demo-cache-sts.yaml`)

Deploy the 3-replica `cache` StatefulSet on `APP_VERSION=v1`:

```bash
kubectl apply -f manifests/03-demo-cache-sts.yaml
kubectl rollout status statefulset/cache -n lab-rollout --timeout=120s
for i in 0 1 2; do
  echo -n "cache-$i: "
  kubectl exec -n lab-rollout "cache-$i" -- printenv APP_VERSION
done
```

Pin `partition: 2` and bump `APP_VERSION` to `v2` so only `cache-2` updates:

```bash
kubectl patch statefulset cache -n lab-rollout --type='merge' -p '{
  "spec": {
    "updateStrategy": {
      "type": "RollingUpdate",
      "rollingUpdate": {"partition": 2}
    },
    "template": {
      "spec": {
        "containers": [{"name": "cache", "env": [{"name": "APP_VERSION", "value": "v2"}]}]
      }
    }
  }
}'
kubectl rollout status statefulset/cache -n lab-rollout --timeout=120s
for i in 0 1 2; do
  echo -n "cache-$i: "
  kubectl exec -n lab-rollout "cache-$i" -- printenv APP_VERSION
done
```

`cache-2` prints `v2`, while `cache-0` and `cache-1` remain on `v1`. Lower `partition` to `0` to complete the rollout in reverse order (`cache-1`, then `cache-0`):

```bash
kubectl patch statefulset cache -n lab-rollout --type='merge' -p '{"spec":{"updateStrategy":{"rollingUpdate":{"partition":0}}}}'
kubectl rollout status statefulset/cache -n lab-rollout --timeout=120s
```

### 3. Manual Control with `OnDelete`

Switch `updateStrategy.type` to `OnDelete` and set `APP_VERSION=v3`. No Pod restarts until you explicitly delete it:

```bash
kubectl patch statefulset cache -n lab-rollout --type='strategic' -p '{
  "spec": {
    "updateStrategy": {"type": "OnDelete", "$retainKeys": ["type"]},
    "template": {
      "spec": {
        "containers": [{"name": "cache", "env": [{"name": "APP_VERSION", "value": "v3"}]}]
      }
    }
  }
}'
kubectl exec -n lab-rollout cache-0 -- printenv APP_VERSION
kubectl delete pod cache-0 -n lab-rollout
kubectl wait --for=condition=Ready pod/cache-0 -n lab-rollout --timeout=60s
kubectl exec -n lab-rollout cache-0 -- printenv APP_VERSION
```

### 4. PodDisruptionBudget Enforcement (`manifests/04-demo-cache-pdb.yaml`)

Apply `cache-pdb` (`minAvailable: 2`) and inspect `DISRUPTIONS ALLOWED`:

```bash
kubectl apply -f manifests/04-demo-cache-pdb.yaml
kubectl get pdb cache-pdb -n lab-rollout
```

With 3 Ready Pods, `ALLOWED DISRUPTIONS` is `1`. Send an eviction request for `cache-2` directly through the Kubernetes Eviction API (works on single-node K3s without needing a second node):

```bash
kubectl create --raw "/api/v1/namespaces/lab-rollout/pods/cache-2/eviction" -f - <<'EOF'
{
  "apiVersion": "policy/v1",
  "kind": "Eviction",
  "metadata": {
    "name": "cache-2",
    "namespace": "lab-rollout"
  }
}
EOF
```

Immediately try evicting `cache-1` while `cache-2` is still restarting—the API server rejects it with `Cannot evict pod as it would violate the pod's disruption budget` (HTTP `429`). If you added a second EC2 agent node, running `kubectl drain <AGENT_NODE_NAME> --ignore-daemonsets --delete-emptydir-data` exercises the exact same Eviction API check (remember to run `kubectl uncordon <AGENT_NODE_NAME>` afterward).

## Broken Lab Challenge: Fix `quorum` Rollout and PDB (`manifests/05-broken-quorum-rollout.yaml`)

Apply the broken challenge manifest:

```bash
kubectl apply -f manifests/05-broken-quorum-rollout.yaml
kubectl get sts,pods,pdb -n lab-rollout
```

Inspect the StatefulSet and PDB (`kubectl describe sts quorum -n lab-rollout` and `kubectl describe pdb quorum-pdb -n lab-rollout`), then fix `manifests/05-broken-quorum-rollout.yaml` so that:

1. Headless Service `quorum-headless` (`clusterIP: None`, port `8080`) selects `app: quorum`.
2. StatefulSet `quorum` (`serviceName: quorum-headless`, `replicas: 3`) uses `RollingUpdate` with `partition: 0` so all 3 Pods (`quorum-0`, `quorum-1`, `quorum-2`) roll out to `APP_VERSION=v2`.
3. `volumeClaimTemplates` defines `quorum-data` (`128Mi`, `ReadWriteOnce`, `storageClassName: local-path`) mounted at `/var/lib/quorum`, writing `APP_VERSION` into `/var/lib/quorum/version.txt`.
4. Pod and container `securityContext` enforce `runAsNonRoot: true`, `runAsUser: 1000`, `fsGroup: 2000`, `seccompProfile.type: RuntimeDefault`, `allowPrivilegeEscalation: false`, and `capabilities.drop: ["ALL"]`.
5. `PodDisruptionBudget` `quorum-pdb` selects `app: quorum` with `minAvailable: 2` (leaving `disruptionsAllowed: 1` when all 3 Pods are Ready instead of deadlocking drains with `minAvailable: 3`).

> **Tip:** Compare against `solutions/quorum-rollout.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete namespace lab-rollout
```
