# Module 06: Kubernetes

## Section 03: Networking and Ingress

### Lab 01: Services (ClusterIP, NodePort, and DNS Discovery)

> **Curriculum Path:** `06-kubernetes/03-networking-and-ingress/lab-01-services-clusterip-nodeport`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Expose Deployments internally using **ClusterIP** Services (`kubectl expose` and declarative YAML).
- Verify internal cluster DNS service discovery (`<service>.<namespace>.svc.cluster.local`) via CoreDNS.
- Expose applications externally on every node's IP address using **NodePort** Services (`30000–32767`).
- Inspect `Endpoints` and `EndpointSlices` to verify how Services dynamically track healthy Pod IPs.
- Diagnose and resolve a broken Service (`0` endpoints) caused by label-selector and `targetPort` mismatches.

---

### 📋 Prerequisites

- Access to a running Kubernetes cluster (K3s on Ubuntu 24.04 EC2, Minikube, Kind, or cloud cluster).
- `kubectl` installed and configured for your non-root user.
- Completion of **Section 02 (`02-workloads-and-probes`)**.

---

### 🛠️ Part 1: ClusterIP Services & CoreDNS Service Discovery

Pods are ephemeral—when a Pod restarts, its IP address changes. A **ClusterIP** Service provides a stable virtual IP and internal DNS name that load-balances traffic across all matching `Ready` Pods.

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/03-networking-and-ingress/lab-01 && cd ~/k8s-labs/03-networking-and-ingress/lab-01
```

#### 1.2 Deploying a Backend Application & Exposing via ClusterIP

1. **Create a 3-replica `backend-api` Deployment:**

   ```bash
   kubectl create deployment backend-api --image=nginx:1.25-alpine --replicas=3 --port=80
   kubectl rollout status deployment/backend-api
   ```

2. **Bootstrap a `ClusterIP` Service manifest using `kubectl expose --dry-run`:**

   ```bash
   kubectl expose deployment backend-api --name=backend-svc --port=8080 --target-port=80 --type=ClusterIP --dry-run=client -o yaml > backend-clusterip.yaml
   ```

   _(Notice how the Service listens on port `8080` internally and forwards traffic to container `targetPort: 80`.)_

3. **Apply the Service manifest and inspect its Endpoints:**
   ```bash
   kubectl apply -f backend-clusterip.yaml
   kubectl get svc backend-svc
   kubectl get endpoints backend-svc
   kubectl get endpointslices -l kubernetes.io/service-name=backend-svc
   ```
   _Checkpoint:_ Confirm `ENDPOINTS` lists all 3 Pod IP addresses on port `:80`.

#### 1.3 Testing Internal DNS Resolution Across Namespaces

1. **Launch an ephemeral debug Pod to test DNS and HTTP connectivity:**
   ```bash
   kubectl run dns-client --image=busybox:1.36 -it --rm --restart=Never -- /bin/sh
   ```
   Inside the Pod, run:
   ```sh
   nslookup backend-svc
   nslookup backend-svc.default.svc.cluster.local
   wget -qO- http://backend-svc:8080 | head -n 6
   exit
   ```

---

### 🛠️ Part 2: Exposing Workloads Externally with NodePort

A **NodePort** Service builds on top of `ClusterIP` by opening a static port (`30000–32767`) on every node in your cluster, forwarding external traffic to the Service.

1. **Create a manifest named `web-nodeport.yaml`:**

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: public-web
   spec:
     replicas: 2
     selector:
       matchLabels:
         app: public-web
     template:
       metadata:
         labels:
           app: public-web
       spec:
         containers:
           - name: nginx
             image: nginx:1.25-alpine
             ports:
               - containerPort: 80
   ---
   apiVersion: v1
   kind: Service
   metadata:
     name: public-web-np
   spec:
     type: NodePort
     selector:
       app: public-web
     ports:
       - port: 80
         targetPort: 80
         nodePort: 30080
   ```

2. **Apply the manifest:**

   ```bash
   kubectl apply -f web-nodeport.yaml
   kubectl get svc public-web-np
   ```

3. **Test external connectivity directly via your node's IP on port `30080`:**
   ```bash
   NODE_IP=\$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
   curl -I "http://\${NODE_IP}:30080"
   ```
   _(If your AWS EC2 Security Group allows inbound TCP `30080`, you can also open `http://<EC2-PUBLIC-IP>:30080` in your browser!)_

---

### 🚨 Part 3: Troubleshooting Broken Services (`0` Endpoints & Port Mismatches)

Create a file named `broken-services.yaml` containing a Deployment and two broken Services:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: catalog
      tier: api
  template:
    metadata:
      labels:
        app: catalog
        tier: api
    spec:
      containers:
        - name: nginx
          image: nginx:1.25-alpine
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: catalog-broken-selector
spec:
  type: ClusterIP
  selector:
    app: catalog-service
    tier: api
  ports:
    - port: 80
      targetPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: catalog-broken-port
spec:
  type: ClusterIP
  selector:
    app: catalog
    tier: api
  ports:
    - port: 80
      targetPort: 8080
```

1. **Apply `broken-services.yaml`:**

   ```bash
   kubectl apply -f broken-services.yaml
   ```

2. **Inspect the Endpoints for both Services:**

   ```bash
   kubectl get endpoints catalog-broken-selector catalog-broken-port
   ```

   _Checkpoint:_ Notice `catalog-broken-selector` has `<none>` endpoints, while `catalog-broken-port` has endpoints pointing to `:8080` (where nothing is listening!).

3. **Your Debugging Tasks:**
   - **Task A (`catalog-broken-selector`):** Fix the `spec.selector` label mismatch so `kubectl get endpoints catalog-broken-selector` populates with the 2 `catalog-app` Pod IPs.
   - **Task B (`catalog-broken-port`):** Fix `targetPort` to match the container's listening port (`80`), re-apply `broken-services.yaml`, and verify connectivity via an ephemeral Pod (`kubectl run tmp-curl --image=busybox:1.36 -it --rm --restart=Never -- wget -qO- http://catalog-broken-port`).

---

### 🧪 Part 4: Lab Self-Check

Before cleaning up your resources, run the verification script (if provided in your lab folder) to confirm all tasks are complete:

```bash
chmod +x verify-lab.sh
./verify-lab.sh
```

---

### 🧹 Part 5: Cleanup

Remove all resources created during this lab:

```bash
kubectl delete deployment backend-api public-web catalog-app
kubectl delete service backend-svc public-web-np catalog-broken-selector catalog-broken-port
```

---

### ✅ Lab Verification Checklist

- [ ] Bootstrapped `backend-clusterip.yaml` via `kubectl expose --dry-run=client -o yaml` and verified CoreDNS resolution.
- [ ] Exposed `public-web` externally via `NodePort` (`30080`) and verified HTTP response.
- [ ] Inspected `Endpoints` and `EndpointSlices` to verify Service-to-Pod wiring.
- [ ] Diagnosed and fixed both a selector mismatch (`0` endpoints) and a `targetPort` mismatch.
