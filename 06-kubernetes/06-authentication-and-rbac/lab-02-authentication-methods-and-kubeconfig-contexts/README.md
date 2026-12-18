# Lab 02: Authentication Methods and Multi-Context Kubeconfigs

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-02-authentication-methods-and-kubeconfig-contexts`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `lab-auth`

## Lab Description

In this hands-on lab, you compare how `kube-apiserver` authenticates requests across X.509 client certificates, short-lived bound bearer tokens (`kubectl create token`), and OIDC/webhook bearer-token flows on single-node K3s (Ubuntu 24.04 EC2). You assemble and flatten a multi-context `kubeconfig` using `KUBECONFIG` and `kubectl config view --flatten`, verify active identities with `kubectl auth whoami`, and then diagnose and repair a broken multi-context `kubeconfig` challenge verified by `lab-verify.sh`.

## Concepts Overview

Kubernetes chains multiple authenticator plugins inside `kube-apiserver`. The first authenticator that succeeds sets the request's username and groups; if none match, the API server returns `401 Unauthorized` (unless anonymous auth is enabled):

| Method                       | Credential Sent on Wire                                           | Rotation & Expiry                                     | Production Fit                                            |
| :--------------------------- | :---------------------------------------------------------------- | :---------------------------------------------------- | :-------------------------------------------------------- |
| **X.509 client cert**        | TLS client certificate signed by `client-ca.crt`                  | Renew via CSR before `expirationSeconds`              | Break-glass admins, control-plane components              |
| **Bound ServiceAccount JWT** | `Authorization: Bearer <jwt>` signed by API server SA key         | Short-lived (`--duration=1h`), audience-scoped        | CI/CD runners, in-cluster workloads, temporary CLI access |
| **OIDC / Webhook token**     | `Authorization: Bearer <id-token>` verified against IdP / webhook | Managed by SSO provider (`kubelogin`, AWS IAM, Okta)  | Day-to-day human engineering teams                        |
| **Static token file**        | Plaintext CSV passed via `--token-auth-file`                      | Manual file edit + API server restart (no revocation) | Avoid in production; lab/bootstrap debugging only         |

> **K3s Authenticator Note:** Inspect `/etc/rancher/k3s/config.yaml` (if present) when customizing API server flags via `kube-apiserver-arg:` (for example `--oidc-issuer-url` or `--authentication-token-webhook-config-file`). Always keep `/etc/rancher/k3s/k3s.yaml` untouched as your recovery admin file.

## Architecture

```text
[Workstation CLI: kubectl]
  |
  +--> Context: cert-viewer@k3s-lab  ---> TLS client cert (CN=rohan, O=readonly-ops)
  +--> Context: token-deployer@k3s-lab -> Bearer JWT (system:serviceaccount:lab-auth:ci-bot)
  |
  v
[K3s kube-apiserver (:6443, server-ca.crt)]
  |
  +--> X.509 Authenticator (client-ca.crt) ------------> user="rohan", groups=["readonly-ops"]
  +--> ServiceAccount JWT Authenticator (sa.pub) ------> user="system:serviceaccount:lab-auth:ci-bot"
  +--> OIDC / Webhook Authenticator (when configured) -> user="sso-user", groups=["sso-group"]
  |
  v
[kubectl auth whoami] ---> Returns resolved Username & Groups (SelfSubjectReview)

[Challenge: /tmp/auth-lab/team.kubeconfig]
  |
  +--> current-context: oncall@k3s-lab
  +--> cluster server: https://127.0.0.1:6443 + embedded server-ca.crt
  +--> user: oncall-sa (valid bearer JWT for system:serviceaccount:lab-auth:oncall-sa)
```

### How the Diagram Flows

- **Client certificate context (`cert-viewer@k3s-lab`):** Authenticates during the TLS handshake using `client-ca.crt` trust without sending an `Authorization` header.
- **Bearer token context (`token-deployer@k3s-lab`):** Verifies the API server with `server-ca.crt` and sends a time-bounded ServiceAccount JWT minted by `kubectl create token`.
- **Merged kubeconfig (`KUBECONFIG=fileA:fileB`):** `kubectl config view --flatten --raw` combines separate clusters, users, and contexts into one self-contained file with inline base64 certs and tokens.
- **Challenge path (`/tmp/auth-lab/team.kubeconfig`):** Fixes a misconfigured server endpoint, missing `server-ca.crt` CA data, invalid bearer token, and wrong `current-context` so `kubectl auth whoami` resolves `system:serviceaccount:lab-auth:oncall-sa`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-02-authentication-methods-and-kubeconfig-contexts/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace-and-identities.yaml
│   ├── 02-demo-cert-csr-template.yaml
│   └── 03-broken-team-kubeconfig.yaml
└── solutions/
    └── team-kubeconfig.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
mkdir -p /tmp/auth-lab && chmod 700 /tmp/auth-lab
sudo cp /var/lib/rancher/k3s/server/tls/server-ca.crt /tmp/auth-lab/server-ca.crt
sudo chown "(id -u):(id -g)" /tmp/auth-lab/server-ca.crt
kubectl get nodes
```

## Guided Explanations & Demos

### 1. Namespace, ServiceAccounts, and RBAC (`manifests/01-namespace-and-identities.yaml`)

```bash
kubectl apply -f manifests/01-namespace-and-identities.yaml
kubectl get sa,role,rolebinding -n lab-auth
```

### 2. Build Two Separate Kubeconfigs (X.509 Cert vs. Short-Lived Bearer JWT)

Issue a short-lived X.509 cert for `rohan` (`O=readonly-ops`):

```bash
openssl ecparam -name prime256v1 -genkey -noout -out /tmp/auth-lab/rohan.key
chmod 600 /tmp/auth-lab/rohan.key
openssl req -new -key /tmp/auth-lab/rohan.key -subj "/CN=rohan/O=readonly-ops" -out /tmp/auth-lab/rohan.csr

export ROHAN_CSR_B64="\$(base64 -w0 < /tmp/auth-lab/rohan.csr)"
envsubst < manifests/02-demo-cert-csr-template.yaml | kubectl apply -f -
kubectl certificate approve rohan-auth-csr
kubectl get csr rohan-auth-csr -o jsonpath='{.status.certificate}' | base64 -d > /tmp/auth-lab/rohan.crt

kubectl config --kubeconfig=/tmp/auth-lab/cert.kubeconfig set-cluster k3s-lab \
  --server="https://127.0.0.1:6443" \
  --certificate-authority=/tmp/auth-lab/server-ca.crt \
  --embed-certs=true
kubectl config --kubeconfig=/tmp/auth-lab/cert.kubeconfig set-credentials rohan \
  --client-certificate=/tmp/auth-lab/rohan.crt \
  --client-key=/tmp/auth-lab/rohan.key \
  --embed-certs=true
kubectl config --kubeconfig=/tmp/auth-lab/cert.kubeconfig set-context cert-viewer@k3s-lab \
  --cluster=k3s-lab --namespace=lab-auth --user=rohan
kubectl config --kubeconfig=/tmp/auth-lab/cert.kubeconfig use-context cert-viewer@k3s-lab
```

Now mint a 1-hour bound bearer token for `ci-bot` and store it in a second kubeconfig:

```bash
CI_TOKEN="\$(kubectl create token ci-bot -n lab-auth --duration=1h)"

kubectl config --kubeconfig=/tmp/auth-lab/token.kubeconfig set-cluster k3s-lab \
  --server="https://127.0.0.1:6443" \
  --certificate-authority=/tmp/auth-lab/server-ca.crt \
  --embed-certs=true
kubectl config --kubeconfig=/tmp/auth-lab/token.kubeconfig set-credentials ci-bot \
  --token="\${CI_TOKEN}"
kubectl config --kubeconfig=/tmp/auth-lab/token.kubeconfig set-context token-deployer@k3s-lab \
  --cluster=k3s-lab --namespace=lab-auth --user=ci-bot
kubectl config --kubeconfig=/tmp/auth-lab/token.kubeconfig use-context token-deployer@k3s-lab
```

### 3. Merge Contexts Safely and Compare `kubectl auth whoami`

```bash
KUBECONFIG=/tmp/auth-lab/cert.kubeconfig:/tmp/auth-lab/token.kubeconfig \
  kubectl config view --flatten --raw > /tmp/auth-lab/merged.kubeconfig
chmod 600 /tmp/auth-lab/merged.kubeconfig

kubectl --kubeconfig=/tmp/auth-lab/merged.kubeconfig config get-contexts
kubectl --kubeconfig=/tmp/auth-lab/merged.kubeconfig --context=cert-viewer@k3s-lab auth whoami
kubectl --kubeconfig=/tmp/auth-lab/merged.kubeconfig --context=token-deployer@k3s-lab auth whoami
```

## Broken Lab Challenge: Repair `/tmp/auth-lab/team.kubeconfig` (`manifests/03-broken-team-kubeconfig.yaml`)

Copy the broken kubeconfig template into `/tmp/auth-lab/team.kubeconfig` and test it:

```bash
cp manifests/03-broken-team-kubeconfig.yaml /tmp/auth-lab/team.kubeconfig
chmod 600 /tmp/auth-lab/team.kubeconfig
kubectl --kubeconfig=/tmp/auth-lab/team.kubeconfig auth whoami
```

Fix `/tmp/auth-lab/team.kubeconfig` (with permissions `0600`) so that:

1. Cluster `k3s-lab` points to `https://127.0.0.1:6443` and embeds K3s's base64-encoded `/tmp/auth-lab/server-ca.crt` in `certificate-authority-data` (without `insecure-skip-tls-verify: true`).
2. User `oncall-sa` carries a valid short-lived bearer token minted via `kubectl create token oncall-sa -n lab-auth --duration=1h`.
3. `current-context` is set to `oncall@k3s-lab` (targeting cluster `k3s-lab`, namespace `lab-auth`, and user `oncall-sa`).
4. `kubectl --kubeconfig=/tmp/auth-lab/team.kubeconfig auth whoami` returns `system:serviceaccount:lab-auth:oncall-sa`, can `list` Pods in `lab-auth`, and is denied `delete` on Pods in `lab-auth`.

> **Tip:** Compare your structure against `solutions/team-kubeconfig.yaml` (`SERVER_CA_B64` and `ONCALL_TOKEN` substituted via `envsubst`) if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete csr rohan-auth-csr --ignore-not-found
kubectl delete namespace lab-auth
rm -rf /tmp/auth-lab
```
