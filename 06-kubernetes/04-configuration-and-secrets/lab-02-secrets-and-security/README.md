# Module 06: Kubernetes

## Section 04: Configuration and Secrets

### Lab 02: Secrets, ImagePullSecrets, TLS, and Security Best Practices

> **Curriculum Path:** `06-kubernetes/04-configuration-and-secrets/lab-02-secrets-and-security`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Create **Opaque**, **TLS (`kubernetes.io/tls`)**, and **Container Registry (`kubernetes.io/dockerconfigjson`)** Secrets using imperative CLI workflows (`--dry-run=client -o yaml`) and declarative `stringData` manifests.
- Mount Secrets securely as read-only files (`0400` permissions) in `tmpfs` memory rather than exposing sensitive values via environment variables.
- Configure `imagePullSecrets` on a Pod to pull images from private container registries.
- Lock production credentials using `immutable: true` and diagnose `CreateContainerConfigError` caused by missing Secret keys.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` and `openssl` installed on your workstation/EC2 VM (Ubuntu 24.04 includes `openssl` by default).
- Completion of **Lab 01 (`lab-01-configmaps`)**.

---

### 🛠️ Part 1: Creating Secrets (Imperative & `stringData` Declarative)

Unlike ConfigMaps, **Secrets** are stored in `tmpfs` (RAM) on worker nodes rather than written to disk, and `kubectl get/describe` masks their values by default. _(Important: Base64 encoding is obfuscation, not encryption—always pair Secrets with RBAC and encryption at rest in production.)_

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/04-configuration-and-secrets/lab-02 && cd ~/k8s-labs/04-configuration-and-secrets/lab-02
```

#### 1.2 Creating an `Opaque` Secret Imperatively

1. **Create `db-credentials` using `--from-literal`:**

   ```bash
   kubectl create secret generic db-credentials \
     --from-literal=DB_USER=app_admin \
     --from-literal=DB_PASS='S3cr3tP@ssw0rd!'
   ```

2. **Inspect the Secret (notice values are hidden by `kubectl describe`):**

   ```bash
   kubectl describe secret db-credentials
   ```

3. **Decode a Secret key on the fly using `jsonpath` and `base64 -d`:**
   ```bash
   kubectl get secret db-credentials -o jsonpath='{.data.DB_PASS}' | base64 -d; echo ""
   ```

#### 1.3 Creating a Secret Declaratively Using `stringData` & `immutable: true`

Instead of manually running `base64` before writing YAML, use the `stringData` field—Kubernetes automatically base64-encodes `stringData` keys upon submission.

1. **Create `api-token-secret.yaml`:**

   ```yaml
   apiVersion: v1
   kind: Secret
   metadata:
     name: payment-gateway-secret
   type: Opaque
   immutable: true
   stringData:
     API_KEY: "pk_live_98a7bc654def321"
     WEBHOOK_SECRET: "whsec_prod_00998877"
   ```

2. **Apply and verify:**
   ```bash
   kubectl apply -f api-token-secret.yaml
   kubectl get secret payment-gateway-secret
   ```

---

### 🛠️ Part 2: Mounting Secrets as Read-Only Volumes (`defaultMode`)

Mounting Secrets as **read-only files** inside `/etc/secrets` is safer than injecting them as environment variables (which can leak in crash dumps, `ps aux`, or debug endpoints).

1. **Create `secure-volume-pod.yaml`:**
   Setting `defaultMode: 0400` restricts file permissions so only the container's owner user can read the Secret file:

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: secure-app-pod
   spec:
     containers:
       - name: app
         image: busybox:1.36
         command: ["/bin/sh", "-c", "ls -la /etc/db-creds && sleep 3600"]
         volumeMounts:
           - name: db-secret-vol
             mountPath: /etc/db-creds
             readOnly: true
     volumes:
       - name: db-secret-vol
         secret:
           secretName: db-credentials
           defaultMode: 0400
   ```

2. **Apply and inspect the mounted Secret file permissions and contents:**
   ```bash
   kubectl apply -f secure-volume-pod.yaml
   kubectl exec secure-app-pod -- ls -lL /etc/db-creds
   kubectl exec secure-app-pod -- cat /etc/db-creds/DB_USER; echo ""
   ```
   _Checkpoint:_ Confirm the mounted file permissions display `-r--------` (`0400`) and `DB_USER` outputs `app_admin`.

---

### 🛠️ Part 3: TLS Secrets & `imagePullSecrets`

Kubernetes includes built-in Secret types for TLS certificates (`kubernetes.io/tls`) and private container registry credentials (`kubernetes.io/dockerconfigjson`).

#### 3.1 Generating a TLS Secret

1. **Generate a self-signed certificate and private key for `shop.local`:**

   ```bash
   openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
     -keyout tls.key -out tls.crt \
     -subj "/CN=shop.local/O=DevOpsLab"
   ```

2. **Create a `kubernetes.io/tls` Secret from the generated files:**
   ```bash
   kubectl create secret tls shop-tls-cert --cert=tls.crt --key=tls.key
   kubectl describe secret shop-tls-cert
   ```
   _Checkpoint:_ Confirm `Type: kubernetes.io/tls` with keys `tls.crt` and `tls.key`.

#### 3.2 Bootstrapping a Docker Registry `imagePullSecret`

1. **Generate a `docker-registry` Secret manifest using `--dry-run`:**

   ```bash
   kubectl create secret docker-registry regcred \
     --docker-server=https://example.com \
     --docker-username=ci-robot \
     --docker-password=super-secret-token \
     --docker-email=devops@example.com \
     --dry-run=client -o yaml > regcred-secret.yaml
   ```

2. **Apply the Secret and attach it to a Pod via `spec.imagePullSecrets`:**
   ```bash
   kubectl apply -f regcred-secret.yaml
   ```
   Create `private-registry-pod.yaml`:
   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: registry-auth-pod
   spec:
     imagePullSecrets:
       - name: regcred
     containers:
       - name: nginx
         image: nginx:1.25-alpine
   ```
   Apply and verify:
   ```bash
   kubectl apply -f private-registry-pod.yaml
   kubectl get pod registry-auth-pod
   ```

---

### 🚨 Part 4: Troubleshooting Missing Secret References

Create a file named `broken-secret-pod.yaml` containing a Pod referencing an invalid Secret name and wrong key:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: broken-secret-pod
spec:
  containers:
    - name: backend
      image: busybox:1.36
      command: ["sleep", "3600"]
      env:
        - name: PAYMENT_KEY
          valueFrom:
            secretKeyRef:
              name: payment-gateway-secret
              key: API_TOKEN
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: wrong-db-secret
              key: DB_PASS
```

1. **Apply `broken-secret-pod.yaml` and inspect its failure status:**

   ```bash
   kubectl apply -f broken-secret-pod.yaml
   kubectl get pod broken-secret-pod
   kubectl describe pod broken-secret-pod | grep -A 8 "Events:"
   ```

   _Checkpoint:_ Notice the Pod is stuck in `CreateContainerConfigError` due to `secret "wrong-db-secret" not found` and missing key `API_TOKEN`.

2. **Your Debugging Task:**
   - Fix `key: API_TOKEN` to `key: API_KEY` (matching `payment-gateway-secret` from Part 1.3).
   - Fix `name: wrong-db-secret` to `name: db-credentials` (matching Part 1.2).
   - Re-apply `broken-secret-pod.yaml` and verify `broken-secret-pod` transitions to `1/1 Running`.

---

### 🧪 Part 5: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 6: Cleanup

Remove all cluster resources and local certificate files created during this lab:

```bash
kubectl delete pod secure-app-pod registry-auth-pod broken-secret-pod
kubectl delete secret db-credentials payment-gateway-secret shop-tls-cert regcred
rm -f tls.crt tls.key
```

---

### ✅ Lab Verification Checklist

- [ ] Created `Opaque` Secrets via `--from-literal` and declarative `stringData` (`immutable: true`).
- [ ] Mounted `db-credentials` as a read-only volume with `defaultMode: 0400`.
- [ ] Generated a `kubernetes.io/tls` Secret (`shop-tls-cert`) and a `docker-registry` Secret (`regcred`).
- [ ] Attached `imagePullSecrets` to `registry-auth-pod`.
- [ ] Diagnosed and fixed `CreateContainerConfigError` on `broken-secret-pod`.
