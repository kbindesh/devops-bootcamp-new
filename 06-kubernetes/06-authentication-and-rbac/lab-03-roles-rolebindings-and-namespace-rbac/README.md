# Lab 03: Roles, RoleBindings, Subresources, and Namespace-Scoped RBAC

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-03-roles-rolebindings-and-namespace-rbac`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespaces:** `payments`, `orders`

## Lab Description

In this hands-on lab, you design least-privilege namespace-scoped `Role` and `RoleBinding` manifests on single-node K3s (Ubuntu 24.04 EC2). You practice mapping resources to exact `apiGroups`, granting subresources (`pods/log`, `pods/exec`) separately from parent `pods` permissions, restricting mutations to named objects with `resourceNames`, and auditing effective access using `kubectl auth can-i --as=<user> --as-group=<group>`. Finally, you diagnose and repair a broken on-call RBAC challenge in the `payments` namespace verified by `lab-verify.sh`.

## Concepts Overview

Kubernetes RBAC is **strictly additive** (there are no `deny` rules): every request starts denied unless a matching rule in a bound `Role` or `ClusterRole` grants the exact `(apiGroup, resource/subresource, verb, resourceName)` tuple inside the target namespace.

| RBAC Field               | Common Production Trap                            | Correct Rule Design                                                           |
| :----------------------- | :------------------------------------------------ | :---------------------------------------------------------------------------- |
| **`apiGroups`**          | Putting `deployments` under `""` (core)           | Use `""` for `pods`/`configmaps`/`secrets`; `"apps"` for `deployments`        |
| **Subresources**         | Assuming `pods` `get`/`list` allows logs or exec  | Add explicit rules for `"pods/log"` (`get`) and `"pods/exec"` (`create`)      |
| **`resourceNames`**      | Using `resourceNames` with `list` or `watch`      | Pair `resourceNames` only with `get`, `update`, `patch`, or `delete`          |
| **Workload vs. Secrets** | Granting `create` on `deployments` without review | Anyone who can create Pods/Deployments can mount any Secret in that namespace |

> **K3s Authorization Order:** K3s runs `kube-apiserver` with `--authorization-mode=Node,RBAC` by default. `Node` handles kubelet self-requests; human users, groups, and `ServiceAccount`s are evaluated by `RBAC`.

## Architecture

```text
[Impersonated User: priya | Group: checkout-dev]
  |
  v
[RoleBinding: checkout-dev-binding (namespace: payments)]
  |
  v
[Role: checkout-readonly (namespace: payments)]
  +--> apiGroups: [""]      resources: ["pods"]       verbs: ["get", "list", "watch"]
  +--> apiGroups: [""]      resources: ["pods/log"]   verbs: ["get"]
  +--> apiGroups: [""]      resources: ["configmaps"] verbs: ["get"] (resourceNames: ["app-config"])
  |
  +--> Cross-namespace check (namespace: orders) ---> DENIED (RoleBinding is namespace-scoped)

[Challenge: User: kabir | Group: payments-oncall | namespace: payments]
  |
  v
[RoleBinding: payments-oncall-binding] ---> [Role: payments-oncall]
  +--> pods (get, list, watch)
  +--> pods/log (get) + pods/exec (create)
  +--> deployments in apiGroups: ["apps"] (get, list, watch)
  +--> secrets ---> DENIED
```

### How the Diagram Flows

- **Demo path (`priya` in `checkout-dev`):** Bound only inside `payments`, allowing Pod inspection, log tailing via `pods/log`, and reading the single ConfigMap `app-config` via `resourceNames`. The same identity gets `no` for every query in `orders`.
- **Subresource path (`pods/log` and `pods/exec`):** Kubernetes checks `kubectl logs` as `get` on `pods/log` and `kubectl exec` as `create` on `pods/exec`.
- **Challenge path (`kabir` in `payments-oncall`):** Repairs missing subresource rules, wrong `apiGroups` on `deployments`, an over-broad `secrets` grant, and a broken `RoleBinding` subject kind so `kabir` can triage `payments` without reading Secrets or touching `orders`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-03-roles-rolebindings-and-namespace-rbac/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespaces-and-workloads.yaml
│   ├── 02-demo-checkout-rbac.yaml
│   └── 03-broken-oncall-rbac.yaml
└── solutions/
    └── oncall-rbac.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
```

## Guided Explanations & Demos

### 1. Namespaces and Sample Workloads (`manifests/01-namespaces-and-workloads.yaml`)

Create `payments` and `orders` along with ConfigMaps (`app-config`, `db-settings`), a Secret (`stripe-key`), and a Deployment (`checkout-api`):

```bash
kubectl apply -f manifests/01-namespaces-and-workloads.yaml
kubectl rollout status deployment/checkout-api -n payments --timeout=90s
kubectl get configmap,secret,pods -n payments
```

### 2. Least-Privilege Role, Subresources, and `resourceNames` (`manifests/02-demo-checkout-rbac.yaml`)

Apply `checkout-readonly` and `checkout-dev-binding`, then test effective access using impersonation (`--as` / `--as-group`):

```bash
kubectl apply -f manifests/02-demo-checkout-rbac.yaml

kubectl auth can-i list pods -n payments --as=priya --as-group=checkout-dev
kubectl auth can-i get pods/log -n payments --as=priya --as-group=checkout-dev
kubectl auth can-i get configmap/app-config -n payments --as=priya --as-group=checkout-dev
kubectl auth can-i get configmap/db-settings -n payments --as=priya --as-group=checkout-dev
kubectl auth can-i list pods -n orders --as=priya --as-group=checkout-dev
```

Run a real log fetch as `priya`:

```bash
kubectl logs deployment/checkout-api -n payments --as=priya --as-group=checkout-dev
```

## Broken Lab Challenge: Fix On-Call RBAC in `payments` (`manifests/03-broken-oncall-rbac.yaml`)

Apply the broken on-call RBAC manifest:

```bash
kubectl apply -f manifests/03-broken-oncall-rbac.yaml
kubectl auth can-i --list -n payments --as=kabir --as-group=payments-oncall
```

Diagnose why `kabir` (member of group `payments-oncall`) cannot inspect Pods, tail logs, exec into Pods, or check `deployments` in `payments`—and why `secrets` must stay denied—then fix `manifests/03-broken-oncall-rbac.yaml` so that:

1. `Role` `payments-oncall` in namespace `payments` grants:
   - `get`, `list`, `watch` on `pods` (`apiGroups: [""]`)
   - `get` on `pods/log` (`apiGroups: [""]`)
   - `create` on `pods/exec` (`apiGroups: [""]`)
   - `get`, `list`, `watch` on `deployments` (`apiGroups: ["apps"]`)
   - Zero access to `secrets`.
2. `RoleBinding` `payments-oncall-binding` in namespace `payments` binds `kind: Group`, `name: payments-oncall` (`apiGroup: rbac.authorization.k8s.io`) to `Role` `payments-oncall`.
3. `kabir` (`--as=kabir --as-group=payments-oncall`) has no permissions in namespace `orders`.

> **Tip:** Compare against `solutions/oncall-rbac.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete namespace payments orders
```
