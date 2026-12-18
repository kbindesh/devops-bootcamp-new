# Lab 07: NetworkPolicies and Zero-Trust Pod Isolation

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-07-networkpolicies-and-zero-trust-isolation`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2, built-in `kube-router` policy enforcement)  
> **Namespaces:** `payments`, `debug`

## Lab Description

RBAC controls who can call `kube-apiserver`, while `NetworkPolicy` controls which Pods can send or receive L3/L4 network traffic once inside the cluster. In this hands-on lab on single-node K3s (Ubuntu 24.04 EC2), you apply a default-deny `Ingress` and `Egress` baseline, restore CoreDNS lookups on UDP/TCP port `53`, distinguish YAML `AND` vs. `OR` semantics when combining `namespaceSelector` and `podSelector`, and scope external egress with `ipBlock` + `except`. Finally, you diagnose and repair a broken `payments` policy set where DNS and database traffic fail while the `debug` namespace still reaches `postgres`, verified by `lab-verify.sh`.

## Concepts Overview

By default, every Pod in Kubernetes accepts traffic from any source and sends traffic to any destination. Once **at least one** `NetworkPolicy` selects a Pod for `Ingress` or `Egress`, unmatched traffic in that direction is dropped:

| Rule Pattern                | YAML Shape                                                       | Effective Match                                                                               | Production Pitfall                                                            |
| :-------------------------- | :--------------------------------------------------------------- | :-------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------- |
| **Default deny all**        | `podSelector: {}`, `policyTypes: [Ingress, Egress]`              | Drops all unmatched inbound and outbound packets                                              | Forgetting DNS port `53` breaks every Service hostname lookup                 |
| **Combined `AND` selector** | Single list item with both `namespaceSelector` and `podSelector` | Pod must match **both** namespace label AND Pod label                                         | Putting a `-` before `podSelector` turns `AND` into `OR`                      |
| **Split `OR` selector**     | Two separate `-` list items under `from` or `to`                 | Matches **any** Pod in that namespace **OR** matching Pod label in the policy's own namespace | Accidentally opens `postgres` to every Pod in an untrusted namespace          |
| **`ipBlock` with `except`** | `cidr: 0.0.0.0/0` + `except: [169.254.169.254/32, 10.0.0.0/8]`   | Allows public egress while blocking EC2 IMDS and private RFC1918 networks                     | Without `except`, compromised Pods can query EC2 metadata (`169.254.169.254`) |

> **K3s Enforcement Note:** Default K3s runs `kube-router` for `NetworkPolicy` enforcement (unless started with `--disable-network-policy`). Keep `automountServiceAccountToken: false` alongside `NetworkPolicy` so a compromised container loses both API credentials and lateral network reach.

## Architecture

```text
[Namespace: debug (env: debug)]
  |
  +--> [Pod: net-probe (app: probe)] --X BLOCKED (TCP 5432) --> [Pod: postgres (app: postgres)]

[Namespace: payments (kubernetes.io/metadata.name: payments)]
  |
  +--> [Baseline: default-deny-all] (podSelector: {}, Ingress + Egress denied by default)
  |
  +--> [Pod: api (app: api)]

  |      |
  |      +--> UDP/TCP 53 ---> [Namespace: kube-system (k8s-app: kube-dns)] (ALLOWED)
  |      +--> TCP 5432 -----> [Pod: postgres (app: postgres) in payments]  (ALLOWED)
  |      +--> TCP 443 ------> [0.0.0.0/0 except 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.169.254/32]
  |
  +--> [Pod: postgres (app: postgres)]
         |
         +--> Ingress TCP 5432 ONLY from (namespace: payments AND pod: app=api)
```

### How the Diagram Flows

- **Default-deny baseline (`default-deny-all`):** Selects every Pod in `payments` (`podSelector: {}`) for both `Ingress` and `Egress`, ensuring zero implicit trust.
- **DNS egress path (`allow-dns-egress`):** Permits UDP and TCP port `53` exclusively to Pods labeled `k8s-app: kube-dns` inside namespaces carrying `kubernetes.io/metadata.name: kube-system`.
- **Database tier path (`allow-postgres-from-api` & `allow-api-to-postgres`):** Uses a single YAML list item combining `namespaceSelector` (`kubernetes.io/metadata.name: payments`) and `podSelector` (`app: api`) so only `api` inside `payments` reaches TCP `5432` on `postgres`, dropping probes from `debug`.
- **Metadata-safe external egress (`allow-api-https-egress`):** Allows outbound TCP `443` while carving out private CIDRs and the EC2 Instance Metadata Service (`169.254.169.254/32`).

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-07-networkpolicies-and-zero-trust-isolation/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespaces-and-workloads.yaml
│   ├── 02-demo-default-deny-and-dns.yaml
│   └── 03-broken-payments-netpol.yaml
└── solutions/
    └── payments-netpol.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
kubectl get pods -n kube-system -l k8s-app=kube-dns
```

## Guided Explanations & Demos

### 1. Namespaces, Workloads, and Services (`manifests/01-namespaces-and-workloads.yaml`)

Deploy `api` and a mock TCP `5432` `postgres` listener in `payments`, plus `net-probe` in `debug`:

```bash
kubectl apply -f manifests/01-namespaces-and-workloads.yaml
kubectl wait --for=condition=Ready pod/api pod/postgres -n payments --timeout=60s
kubectl wait --for=condition=Ready pod/net-probe -n debug --timeout=60s
```

Before applying any `NetworkPolicy`, both `api` (`payments`) and `net-probe` (`debug`) can reach `postgres.payments.svc.cluster.local:5432`:

```bash
kubectl exec -n payments api -- nc -zv -w 2 postgres.payments.svc.cluster.local 5432
kubectl exec -n debug net-probe -- nc -zv -w 2 postgres.payments.svc.cluster.local 5432
```

### 2. Default Deny + CoreDNS Allow (`manifests/02-demo-default-deny-and-dns.yaml`)

Apply `default-deny-all` first and watch both DNS and TCP `5432` time out, then inspect `allow-dns-egress` included in the same file:

```bash
kubectl apply -f manifests/02-demo-default-deny-and-dns.yaml
kubectl get networkpolicy -n payments
kubectl exec -n payments api -- nslookup postgres.payments.svc.cluster.local
kubectl exec -n payments api -- nc -zv -w 2 postgres.payments.svc.cluster.local 5432
```

DNS resolution succeeds via UDP/TCP `53` to `kube-system`, while TCP `5432` remains blocked until explicit tier rules are added.

## Broken Lab Challenge: Fix Zero-Trust Policies in `payments` (`manifests/03-broken-payments-netpol.yaml`)

Apply the broken policy bundle and inspect behavior from both `payments/api` and `debug/net-probe`:

```bash
kubectl apply -f manifests/03-broken-payments-netpol.yaml
kubectl exec -n payments api -- nc -zv -w 2 postgres.payments.svc.cluster.local 5432
kubectl exec -n debug net-probe -- nc -zv -w 2 postgres.payments.svc.cluster.local 5432
```

Diagnose why `payments/api` cannot reach `postgres` on TCP `5432` while `debug/net-probe` _can_ connect, then fix `manifests/03-broken-payments-netpol.yaml` so that:

1. `NetworkPolicy` `allow-postgres-from-api` in `payments` selects `app: postgres` (`policyTypes: ["Ingress"]`) and allows TCP `5432` **only** from a single `from` rule combining `namespaceSelector` (`kubernetes.io/metadata.name: payments`) **AND** `podSelector` (`app: api`).
2. `NetworkPolicy` `allow-api-to-postgres` in `payments` selects `app: api` (`policyTypes: ["Egress"]`) and allows TCP `5432` to `podSelector` `app: postgres` inside `namespaceSelector` `kubernetes.io/metadata.name: payments`.
3. `NetworkPolicy` `allow-api-https-egress` in `payments` selects `app: api` (`policyTypes: ["Egress"]`) and allows TCP `443` via `ipBlock` `cidr: 0.0.0.0/0` with `except` containing `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, and `169.254.169.254/32`.
4. `api` in `payments` connects to `postgres.payments.svc.cluster.local:5432`, while `net-probe` in `debug` is blocked from TCP `5432`.

> **Tip:** Compare against `solutions/payments-netpol.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete namespace payments debug
```
