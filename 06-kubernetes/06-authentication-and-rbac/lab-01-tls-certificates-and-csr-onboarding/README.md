# Lab 01: TLS Client Certificates, CSR Onboarding, and Kubeconfig Assembly

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-01-tls-certificates-and-csr-onboarding`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `lab-pki`

## Lab Description

In this hands-on lab, you onboard human and automation identities onto Kubernetes without sharing K3s's root admin credentials (`/etc/rancher/k3s/k3s.yaml`). You generate ECDSA private keys and X.509 Certificate Signing Requests (`CN` mapped to username, `O` mapped to groups), submit and approve them via the `certificates.k8s.io/v1` API, verify signing against K3s's client CA (`/var/lib/rancher/k3s/server/tls/client-ca.crt`), and build a standalone `kubeconfig` tested with `kubectl auth whoami`. Finally, you diagnose and repair a broken contractor CSR and `kubeconfig` challenge verified by `lab-verify.sh`.

## Concepts Overview

Kubernetes does not maintain a built-in `User` database object. Instead, `kube-apiserver` validates client TLS certificates against its configured client CA (`client-ca.crt`) and extracts identity directly from the certificate Subject:

| X.509 Field             | Kubernetes Mapping            | Example                               | Production Note                                    |
| :---------------------- | :---------------------------- | :------------------------------------ | :------------------------------------------------- |
| **`CN` (Common Name)**  | Username                      | `maya`                                | Unique per person or tool; never share certs       |
| **`O` (Organization)**  | Group(s)                      | `payments-dev`                        | Multiple `/O=` entries map to multiple RBAC groups |
| **`signerName`**        | CA controller signing the CSR | `kubernetes.io/kube-apiserver-client` | Required for client authentication certs           |
| **`usages`**            | X.509 KeyUsage / ExtKeyUsage  | `["client auth"]`                     | Missing `client auth` causes handshake rejection   |
| **`expirationSeconds`** | Requested cert TTL            | `86400` (24h)                         | Keeps leaked client certs short-lived              |

> **K3s CA Separation:** K3s stores distinct CAs under `/var/lib/rancher/k3s/server/tls/`: `server-ca.crt` signs the API server's TLS endpoint certificate (used in `clusters[].cluster.certificate-authority-data`), while `client-ca.crt` signs user client certificates (used by `kube-controller-manager` when approving `kubernetes.io/kube-apiserver-client` CSRs).

## Architecture

```text
[Engineer Workstation (Ubuntu 24.04 EC2)]
  |
  +--> openssl (ECDSA P-256) ---> maya.key (0600) + maya.csr (/CN=maya/O=payments-dev)
                                                        |
                                                        v
                                        [CSR: maya-client-csr]
                                        signerName: kubernetes.io/kube-apiserver-client
                                        usages: [client auth]
                                                        |
                                                        v (kubectl certificate approve)
                                        [K3s CSR Controller (client-ca.crt/key)]
                                                        |
                                                        v
                                        [.status.certificate (base64 PEM)]
                                                        |
                                                        v
[maya.kubeconfig] ---> kube-apiserver (6443) ---> Identity: user="maya", groups=["payments-dev"]

[Challenge: contractor CSR + /tmp/pki-lab/contractor.kubeconfig]
  |
  +--> CSR: contractor-csr (/CN=devon/O=auditors, Approved & Issued)
  +--> Kubeconfig: server-ca CA data + devon cert/key ---> kubectl auth whoami == "devon"
```

### How the Diagram Flows

- **Key & CSR path (`maya.key` -> `maya.csr`):** The private key never leaves the client host. Only the base64-encoded CSR enters Kubernetes through `certificates.k8s.io/v1`.
- **Approval & signing path (`maya-client-csr`):** Approving the CSR instructs K3s's controller-manager to sign the public key with `client-ca.key` and populate `.status.certificate`.
- **Authentication path (`maya.kubeconfig`):** `kubectl` verifies the API server using `server-ca.crt` while presenting `maya.crt` and `maya.key`. The API server validates `maya.crt` against `client-ca.crt` and maps `CN=maya` and `O=payments-dev` into the request identity.
- **Challenge path (`contractor-csr` & `/tmp/pki-lab/contractor.kubeconfig`):** Fixes an unapproved/misconfigured CSR and rebuilds `/tmp/pki-lab/contractor.kubeconfig` so `devon` (group `auditors`) authenticates cleanly against K3s without touching `system:admin`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-01-tls-certificates-and-csr-onboarding/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace-and-rbac.yaml
│   ├── 02-demo-csr-template.yaml
│   └── 03-broken-contractor-csr.yaml
└── solutions/
    └── contractor-csr.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
mkdir -p /tmp/pki-lab && chmod 700 /tmp/pki-lab
kubectl get nodes
sudo openssl x509 -in /var/lib/rancher/k3s/server/tls/client-ca.crt -noout -subject -dates
```

## Guided Explanations & Demos

### 1. Namespace and Group RBAC (`manifests/01-namespace-and-rbac.yaml`)

Create `lab-pki` along with group-based `RoleBinding`s for `payments-dev` and `auditors` so certificates carry real authorization as soon as they are issued:

```bash
kubectl apply -f manifests/01-namespace-and-rbac.yaml
kubectl get role,rolebinding -n lab-pki
```

### 2. Generate ECDSA Key, CSR, and Approve (`manifests/02-demo-csr-template.yaml`)

Create a private key and CSR with `CN=maya` and `O=payments-dev`:

```bash
openssl ecparam -name prime256v1 -genkey -noout -out /tmp/pki-lab/maya.key
chmod 600 /tmp/pki-lab/maya.key
openssl req -new \
  -key /tmp/pki-lab/maya.key \
  -subj "/CN=maya/O=payments-dev" \
  -out /tmp/pki-lab/maya.csr
```

Render `manifests/02-demo-csr-template.yaml` with the single-line base64 CSR, submit it, and approve it:

```bash
export CSR_B64="$(base64 -w0 < /tmp/pki-lab/maya.csr)"
envsubst < manifests/02-demo-csr-template.yaml | kubectl apply -f -
kubectl get csr maya-client-csr
kubectl certificate approve maya-client-csr
kubectl get csr maya-client-csr
```

Extract the signed certificate and inspect its issuer, subject, extended key usage, and expiry:

```bash
kubectl get csr maya-client-csr -o jsonpath='{.status.certificate}' | base64 -d > /tmp/pki-lab/maya.crt
openssl x509 -in /tmp/pki-lab/maya.crt -noout -subject -issuer -ext extendedKeyUsage -dates
```

### 3. Assemble a Standalone Kubeconfig and Test Identity

Build `/tmp/pki-lab/maya.kubeconfig` using K3s's server URL and `server-ca.crt` (not `client-ca.crt`) with embedded certs:

```bash
APISERVER="$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')"
sudo cp /var/lib/rancher/k3s/server/tls/server-ca.crt /tmp/pki-lab/server-ca.crt
sudo chown "$(id -u):$(id -g)" /tmp/pki-lab/server-ca.crt

kubectl config --kubeconfig=/tmp/pki-lab/maya.kubeconfig set-cluster k3s-lab \
  --server="${APISERVER}" \
  --certificate-authority=/tmp/pki-lab/server-ca.crt \
  --embed-certs=true

kubectl config --kubeconfig=/tmp/pki-lab/maya.kubeconfig set-credentials maya \
  --client-certificate=/tmp/pki-lab/maya.crt \
  --client-key=/tmp/pki-lab/maya.key \
  --embed-certs=true

kubectl config --kubeconfig=/tmp/pki-lab/maya.kubeconfig set-context maya@k3s-lab \
  --cluster=k3s-lab \
  --namespace=lab-pki \
  --user=maya

kubectl config --kubeconfig=/tmp/pki-lab/maya.kubeconfig use-context maya@k3s-lab
chmod 600 /tmp/pki-lab/maya.kubeconfig
```

Verify identity and RBAC scope:

```bash
kubectl --kubeconfig=/tmp/pki-lab/maya.kubeconfig auth whoami
kubectl --kubeconfig=/tmp/pki-lab/maya.kubeconfig get pods -n lab-pki
kubectl --kubeconfig=/tmp/pki-lab/maya.kubeconfig get secrets -n lab-pki
```

`auth whoami` reports `Username: maya` and `Groups: [payments-dev system:authenticated]`, `get pods` succeeds, and `get secrets` is `Forbidden`.

## Broken Lab Challenge: Onboard Contractor `devon` (`manifests/03-broken-contractor-csr.yaml`)

Generate `devon`'s private key and CSR (`CN=devon`, `O=auditors`), then apply the broken CSR manifest:

```bash
openssl ecparam -name prime256v1 -genkey -noout -out /tmp/pki-lab/devon.key
chmod 600 /tmp/pki-lab/devon.key
openssl req -new \
  -key /tmp/pki-lab/devon.key \
  -subj "/CN=devon/O=auditors" \
  -out /tmp/pki-lab/devon.csr

export DEVON_CSR_B64="\$(base64 -w0 < /tmp/pki-lab/devon.csr)"
envsubst < manifests/03-broken-contractor-csr.yaml | kubectl apply -f -
kubectl get csr contractor-csr
```

Diagnose why `contractor-csr` cannot issue a valid API client certificate, fix `manifests/03-broken-contractor-csr.yaml` (recreating `contractor-csr` since CSR `spec` fields are immutable), approve it, and build `/tmp/pki-lab/contractor.kubeconfig` so that:

1. `CertificateSigningRequest` `contractor-csr` uses `signerName: kubernetes.io/kube-apiserver-client`, `usages: ["client auth"]`, `expirationSeconds: 86400`, and reaches `Approved,Issued`.
2. The issued certificate saved at `/tmp/pki-lab/devon.crt` carries Subject `CN = devon` and `O = auditors`.
3. `/tmp/pki-lab/contractor.kubeconfig` (permissions `0600`) embeds K3s's `server-ca.crt` alongside `/tmp/pki-lab/devon.crt` and `/tmp/pki-lab/devon.key`, authenticating `devon` in group `auditors`.
4. `devon` can `list` ConfigMaps in `lab-pki` (via the pre-created `auditors` binding) and is denied `get` on Secrets in `lab-pki`.

> **Tip:** Compare against `solutions/contractor-csr.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete csr maya-client-csr contractor-csr --ignore-not-found
kubectl delete namespace lab-pki
rm -rf /tmp/pki-lab
```
