# Lab 05: ServiceAccounts, Projected Tokens, and Workload Identity

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-05-serviceaccounts-projected-tokens-and-pod-identity`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `lab-sa`

## Lab Description

In this hands-on lab, you replace default, over-exposed Pod credentials with dedicated workload identities on single-node K3s (Ubuntu 24.04 EC2). You disable automatic token mounting (`automountServiceAccountToken: false`) on Pods that never call the Kubernetes API, mount short-lived, audience-bound JWTs using `projected` volumes (`serviceAccountToken` with `expirationSeconds` and `audience`), validate tokens via the `TokenReview` API, and execute authenticated in-cluster API calls over TLS. Finally, you diagnose and fix a broken controller and frontend workload challenge verified by `lab-verify.sh`.

## Concepts Overview

Every namespace starts with a `default` `ServiceAccount`. By default, Kubernetes mounts a projected API token into `/var/run/secrets/kubernetes.io/serviceaccount/token` inside every Pod—even public-facing workloads that never talk to `kube-apiserver`:

| Mechanism                                 | Token Lifetime & Scope                                        | Security Posture                                             | Production Fit                                                          |
| :---------------------------------------- | :------------------------------------------------------------ | :----------------------------------------------------------- | :---------------------------------------------------------------------- |
| **`default` SA + auto-mount**             | Default audience (`kube-apiserver`), mounted in every Pod     | Wide blast radius if any container is compromised            | Avoid; disable auto-mount on `default`                                  |
| **`automountServiceAccountToken: false`** | No token or CA bundle mounted                                 | Zero Kubernetes API credential on disk                       | All stateless apps, web frontends, and workers that do not call the API |
| **`projected` `serviceAccountToken`**     | Custom `expirationSeconds` (e.g., `3600`) + custom `audience` | Bound to Pod UID; auto-rotates and invalidates on Pod delete | Custom API clients, Vault/AWS/GCP workload identity federation          |
| **Legacy Secret-based SA token**          | Non-expiring static JWT in a `Secret`                         | Never rotates automatically; persists after Pod removal      | Legacy external systems only                                            |

> **Audience Check:** A token minted with `audience: vault.internal` is intentionally rejected by `kube-apiserver` unless the API server is configured to accept that audience. Use `https://cluster.local` when calling K3s's Kubernetes API directly.

## Architecture

```text
[Pod: static-web]
  |
  +--> serviceAccountName: default (automountServiceAccountToken: false)
  +--> /var/run/secrets/kubernetes.io/serviceaccount/token ---> NOT MOUNTED

[Pod: watcher-demo]
  |
  +--> serviceAccountName: watcher-sa (automountServiceAccountToken: false at SA level)
  +--> projected volume: api-token
         +--> serviceAccountToken (audience: https://cluster.local, expirationSeconds: 3600)
         +--> configMap: kube-root-ca.crt (ca.crt)
         |
         v (HTTPS Bearer JWT + ca.crt)
       [https://default.svc]
         |
         v (RoleBinding: watcher-sa -> Role: pod-lister)
       [HTTP 200 OK]

[Challenge Workloads in lab-sa]
  |
  +--> [Pod: public-ui]       ---> automountServiceAccountToken: false (no token file)
  +--> [Pod: release-watcher] ---> serviceAccountName: release-watcher-sa
                                   projected token (audience: https://cluster.local, expirationSeconds: 3600)
                                   RoleBinding -> Role: release-reader (pods, configmaps: get, list)
```

### How the Diagram Flows

- **Zero-token frontend path (`static-web` / `public-ui`):** Setting `automountServiceAccountToken: false` prevents kubelet from mounting a token directory, removing credential theft risk if the container is exploited.
- **Explicit projected token path (`watcher-demo` / `release-watcher`):** Disabling auto-mount on the `ServiceAccount` itself forces Pods to opt in explicitly with a `projected` volume specifying both `audience` and `expirationSeconds`.
- **In-cluster API verification:** The Pod verifies `https://default.svc` with the mounted `ca.crt` and sends its projected JWT in `Authorization: Bearer <token>`, authorized strictly by its namespace `RoleBinding`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-05-serviceaccounts-projected-tokens-and-pod-identity/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-demo-projected-sa.yaml
│   └── 03-broken-workload-identity.yaml
└── solutions/
    └── workload-identity.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
```

## Guided Explanations & Demos

### 1. Namespace Setup (`manifests/01-namespace.yaml`)

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl get namespace lab-sa
```

### 2. Dedicated ServiceAccount + Projected Token (`manifests/02-demo-projected-sa.yaml`)

Apply `watcher-sa` (with `automountServiceAccountToken: false`), its `Role`/`RoleBinding`, and `watcher-demo`:

```bash
kubectl apply -f manifests/02-demo-projected-sa.yaml
kubectl wait --for=condition=Ready pod/watcher-demo -n lab-sa --timeout=60s
```

Decode the projected JWT payload inside `watcher-demo` to inspect `aud`, `exp`, and `kubernetes.io.pod.name`:

```bash
kubectl exec -n lab-sa watcher-demo -- sh -c '
  cut -d. -f2 /var/run/secrets/tokens/api-token | tr "_-" "/+" | base64 -d 2>/dev/null; echo
'
```

Call the Kubernetes API directly from inside `watcher-demo` using the projected token and cluster CA:

```bash
kubectl exec -n lab-sa watcher-demo -- sh -c '
  TOKEN="\$(cat /var/run/secrets/tokens/api-token)"
  wget -qO- \
    --ca-certificate=/var/run/secrets/tokens/ca.crt \
    --header="Authorization: Bearer \${TOKEN}" \
    https://default.svc | head -c 300; echo
'
```

Mint a custom-audience token from the CLI and test how `TokenReview` validates audiences:

````bash
EXTERNAL_JWT="\$(kubectl create token watcher-sa -n lab-sa --audience=vault.internal --duration=15m)"
kubectl create -f - -o yaml  **Tip:** Compare against `solutions/workload-identity.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
````

## Cleanup

```bash
kubectl delete namespace lab-sa
```
