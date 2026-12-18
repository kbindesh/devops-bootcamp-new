# Lab 04: ClusterRoles, Aggregation Rules, and Multi-Team Namespace Isolation

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-04-clusterroles-aggregation-and-multi-team-isolation`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespaces:** `team-alpha`, `team-beta`

## Lab Description

In this hands-on lab, you work with cluster-scoped RBAC on single-node K3s (Ubuntu 24.04 EC2): granting access to cluster-wide resources (`nodes`, `persistentvolumes`, `namespaces`) and `nonResourceURLs` (`/healthz`, `/metrics`), composing modular permissions with `aggregationRule` (`clusterRoleSelectors`), and reusing a single `ClusterRole` template safely inside one namespace by binding it with a `RoleBinding` instead of a `ClusterRoleBinding`. Finally, you diagnose and repair a broken platform auditor RBAC setup leaking `secrets` across team namespaces while blocking cluster health and PV inspection, verified by `lab-verify.sh`.

## Concepts Overview

A `ClusterRole` defines permissions without tying them to a namespace; the **binding object** (`RoleBinding` vs. `ClusterRoleBinding`) decides where those permissions take effect:

| Combination                              | Scope Granted                                                                          | Production Fit                                                                                       |
| :--------------------------------------- | :------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------- |
| **`ClusterRole` + `ClusterRoleBinding`** | Every namespace (including future ones) + cluster-scoped resources + `nonResourceURLs` | Platform SREs, ingress/storage controllers, read-only node monitors                                  |
| **`ClusterRole` + `RoleBinding`**        | **Only** the namespace containing the `RoleBinding`                                    | Defining one reusable `app-viewer` / `app-deployer` template shared across dozens of team namespaces |
| **Aggregated `ClusterRole`**             | Automatically merges rules from labeled child `ClusterRole`s                           | Extending built-in `view` / `edit` roles or custom team roles without editing the parent object      |

> **Critical Audit Rule:** `nonResourceURLs` (such as `/healthz`, `/readyz`, and `/metrics`) exist only at the cluster level—they have no effect inside a namespace `Role` or when bound via a `RoleBinding`.

## Architecture

```text
[Reusable ClusterRole: team-workload-reader]
  |  (pods, configmaps: get, list, watch)
  |
  +---> [RoleBinding in team-alpha] ---> Group: alpha-devs  ---> Allowed ONLY in team-alpha
  +---> [RoleBinding in team-beta]  ---> Group: beta-devs   ---> Allowed ONLY in team-beta

[Aggregated ClusterRole: ops-aggregate-reader]
  |  aggregationRule.clusterRoleSelectors: rbac.example.io/aggregate-to-ops: "true"
  |
  +<--- [Child ClusterRole: ops-ext-events] (events: get, list, watch)

[Challenge: Group: platform-auditors | User: meera]
  |
  +---> [ClusterRole: platform-auditor-cluster] + [ClusterRoleBinding: platform-auditor-binding]
  |       +--> persistentvolumes, nodes (get, list)
  |       +--> nonResourceURLs: ["/healthz", "/metrics"] (get)
  |       +--> secrets ---> DENIED across all namespaces
  |
  +---> [ClusterRole: team-secret-reader] + [RoleBinding in team-alpha ONLY]
          +--> secrets (get, list) in team-alpha ONLY (DENIED in team-beta)
```

### How the Diagram Flows

- **Reusable `ClusterRole` path (`team-workload-reader`):** One `ClusterRole` definition avoids duplicating identical `Role` YAML across teams, while separate `RoleBinding`s keep `alpha-devs` out of `team-beta` and `beta-devs` out of `team-alpha`.
- **Aggregation path (`ops-aggregate-reader`):** K3s's RBAC controller watches for any `ClusterRole` carrying `rbac.example.io/aggregate-to-ops: "true"` and automatically copies its `rules` into `ops-aggregate-reader`.
- **Challenge path (`platform-auditors`):** Replaces an accidental cluster-wide `secrets` grant with cluster-scoped read access to `persistentvolumes`, `nodes`, and `/healthz` + `/metrics`, while scoping `team-secret-reader` strictly to `team-alpha` through a namespace `RoleBinding`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-04-clusterroles-aggregation-and-multi-team-isolation/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespaces-and-secrets.yaml
│   ├── 02-demo-reusable-and-aggregated.yaml
│   └── 03-broken-auditor-rbac.yaml
└── solutions/
    └── auditor-rbac.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
```

## Guided Explanations & Demos

### 1. Team Namespaces and Test Secrets (`manifests/01-namespaces-and-secrets.yaml`)

```bash
kubectl apply -f manifests/01-namespaces-and-secrets.yaml
kubectl get secret -A -l lab=clusterroles-and-isolation
```

### 2. Reusable `ClusterRole` + `aggregationRule` (`manifests/02-demo-reusable-and-aggregated.yaml`)

Apply the reusable role, per-namespace bindings, and aggregated `ClusterRole`:

```bash
kubectl apply -f manifests/02-demo-reusable-and-aggregated.yaml
kubectl auth can-i list pods -n team-alpha --as=ananya --as-group=alpha-devs
kubectl auth can-i list pods -n team-beta --as=ananya --as-group=alpha-devs
kubectl get clusterrole ops-aggregate-reader -o yaml
```

Notice that `alpha-devs` gets `yes` in `team-alpha` and `no` in `team-beta` even though the rules live in a `ClusterRole`, and `ops-aggregate-reader` automatically contains the `events` rule merged from `ops-ext-events`.

## Broken Lab Challenge: Lock Down `platform-auditors` (`manifests/03-broken-auditor-rbac.yaml`)

Apply the broken auditor manifest and observe the cross-namespace leak:

```bash
kubectl apply -f manifests/03-broken-auditor-rbac.yaml
kubectl auth can-i list secrets -n team-beta --as=meera --as-group=platform-auditors
kubectl auth can-i list persistentvolumes --as=meera --as-group=platform-auditors
kubectl auth can-i get /metrics --as=meera --as-group=platform-auditors
```

Fix `manifests/03-broken-auditor-rbac.yaml` (deleting any stale `ClusterRoleBinding` if you change its kind or `roleRef`, since `roleRef` is immutable) so that:

1. `ClusterRole` `platform-auditor-cluster` grants:
   - `get`, `list` on `persistentvolumes` and `nodes` (`apiGroups: [""]`)
   - `get` on `nonResourceURLs: ["/healthz", "/metrics"]`
   - Zero access to `secrets`.
2. `ClusterRoleBinding` `platform-auditor-binding` binds `Group` `platform-auditors` (`apiGroup: rbac.authorization.k8s.io`) to `ClusterRole` `platform-auditor-cluster`.
3. `ClusterRole` `team-secret-reader` grants `get`, `list` on `secrets` (`apiGroups: [""]`), bound to `Group` `platform-auditors` **only** inside `team-alpha` via a `RoleBinding` named `platform-auditors-alpha-secrets` (so `team-beta` Secrets remain denied).

> **Tip:** Compare against `solutions/auditor-rbac.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete clusterrolebinding platform-auditor-binding --ignore-not-found
kubectl delete clusterrole team-workload-reader ops-aggregate-reader ops-ext-events platform-auditor-cluster team-secret-reader --ignore-not-found
kubectl delete namespace team-alpha team-beta
```
