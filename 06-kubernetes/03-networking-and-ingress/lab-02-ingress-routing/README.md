# Module 06: Kubernetes

## Section 03: Networking and Ingress

### Lab 02: Ingress Routing & Kubernetes Gateway API (Traefik)

> **Curriculum Path:** `06-kubernetes/03-networking-and-ingress/lab-02-ingress-routing`

---

### 🎯 Lab Objectives

By the end of this lab, you will be able to:

- Inspect K3s's built-in **Traefik** ingress controller and understand why Kubernetes replaced legacy `ingress-nginx` with **Gateway API**.
- Configure host-based and path-based HTTP routing using the standard `networking.k8s.io/v1` **Ingress** API (`ingressClassName: traefik`).
- Enable K3s's native **Kubernetes Gateway API (`gateway.networking.k8s.io/v1`)** provider via `HelmChartConfig`.
- Deploy role-oriented **Gateway** and **HTTPRoute** resources to perform weighted canary traffic splitting and HTTP header-based routing.
- Diagnose and resolve broken routing caused by missing `ingressClassName`, wrong `pathType`, and unattached `HTTPRoute` `parentRefs`.

---

### 📋 Prerequisites

- Access to a running **K3s cluster** on Ubuntu 24.04 EC2 (with Traefik enabled, which is K3s's default).
- `kubectl` installed and configured for your non-root user.
- Completion of **Lab 01 (`lab-01-services-clusterip-nodeport`)**.

> **Industry Context:** With the legacy community `ingress-nginx` controller retired in March 2026 and the Kubernetes `Ingress` API feature-frozen, modern cloud-native platforms use **Traefik** and the **Kubernetes Gateway API** (`Gateway` + `HTTPRoute`) as the standard for Layer 7 traffic management.

---

### 🛠️ Part 1: Verifying Traefik & Standard `Ingress` Routing

#### 1.1 Workspace Setup

```bash
mkdir -p ~/k8s-labs/03-networking-and-ingress/lab-02 && cd ~/k8s-labs/03-networking-and-ingress/lab-02
```

#### 1.2 Inspecting the Built-In Traefik Controller & IngressClass

1. **Verify the `traefik` Deployment and LoadBalancer Service in `kube-system`:**

   ```bash
   kubectl get deploy,svc -n kube-system -l app.kubernetes.io/name=traefik
   ```

2. **Inspect the default `IngressClass`:**
   ```bash
   kubectl get ingressclass
   ```
   _Checkpoint:_ Confirm `traefik` is listed as the default `IngressClass` (`ingressclass.kubernetes.io/is-default-class: "true"`).

#### 1.3 Deploying Two Backend Microservices (`v1` and `v2`)

1. **Create `apps-and-services.yaml`:**
   We use `hashicorp/http-echo` to return distinct responses from each backend so we can clearly verify routing rules:

   ```yaml
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: store-v1
   spec:
     replicas: 2
     selector:
       matchLabels:
         app: store
         version: v1
     template:
       metadata:
         labels:
           app: store
           version: v1
       spec:
         containers:
           - name: echo
             image: hashicorp/http-echo:1.0.0
             args:
               - "-text=Welcome to Store API v1 (Stable)"
               - "-listen=:8080"
             ports:
               - containerPort: 8080
   ---
   apiVersion: v1
   kind: Service
   metadata:
     name: store-v1-svc
   spec:
     selector:
       app: store
       version: v1
     ports:
       - port: 80
         targetPort: 8080
   ---
   apiVersion: apps/v1
   kind: Deployment
   metadata:
     name: store-v2
   spec:
     replicas: 1
     selector:
       matchLabels:
         app: store
         version: v2
     template:
       metadata:
         labels:
           app: store
           version: v2
       spec:
         containers:
           - name: echo
             image: hashicorp/http-echo:1.0.0
             args:
               - "-text=Welcome to Store API v2 (Canary)"
               - "-listen=:8080"
             ports:
               - containerPort: 8080
   ---
   apiVersion: v1
   kind: Service
   metadata:
     name: store-v2-svc
   spec:
     selector:
       app: store
       version: v2
     ports:
       - port: 80
         targetPort: 8080
   ```

2. **Apply the manifest and wait for Pods to be Ready:**
   ```bash
   kubectl apply -f apps-and-services.yaml
   kubectl rollout status deployment/store-v1 deployment/store-v2
   ```

#### 1.4 Host & Path Routing with `networking.k8s.io/v1` Ingress

1. **Create `store-ingress.yaml` using the modern `spec.ingressClassName` field** (never use the deprecated `kubernetes.io/ingress.class` annotation):

   ```yaml
   apiVersion: networking.k8s.io/v1
   kind: Ingress
   metadata:
     name: store-ingress
   spec:
     ingressClassName: traefik
     rules:
       - host: shop.local
         http:
           paths:
             - path: /v1
               pathType: Prefix
               backend:
                 service:
                   name: store-v1-svc
                   port:
                     number: 80
             - path: /v2
               pathType: Prefix
               backend:
                 service:
                   name: store-v2-svc
                   port:
                     number: 80
   ```

2. **Apply and inspect the Ingress resource:**

   ```bash
   kubectl apply -f store-ingress.yaml
   kubectl get ingress store-ingress
   ```

3. **Test host and path routing using `curl -H "Host: shop.local"`:**
   ```bash
   curl -s -H "Host: shop.local" http://localhost/v1
   curl -s -H "Host: shop.local" http://localhost/v2
   ```
   _Checkpoint:_ `/v1` returns `Welcome to Store API v1 (Stable)` and `/v2` returns `Welcome to Store API v2 (Canary)`.

---

### 🛠️ Part 2: Modern Kubernetes Gateway API (`Gateway` & `HTTPRoute`)

The **Kubernetes Gateway API** (`gateway.networking.k8s.io/v1`) improves on `Ingress` by separating infrastructure ownership (`GatewayClass` & `Gateway` managed by platform engineers) from application routing (`HTTPRoute` managed by app developers), while natively supporting traffic splitting, header matching, and request filters without vendor-specific annotations.

#### 2.1 Enabling Gateway API in K3s Traefik

K3s ships with Traefik v3, where the Gateway API provider can be enabled declaratively via K3s's built-in Helm controller:

1. **Create `/var/lib/rancher/k3s/server/manifests/traefik-gateway-config.yaml`:**

   ```bash
   sudo tee /var/lib/rancher/k3s/server/manifests/traefik-gateway-config.yaml > /dev/null <<'EOF'
   apiVersion: helm.cattle.io/v1
   kind: HelmChartConfig
   metadata:
     name: traefik
     namespace: kube-system
   spec:
     valuesContent: |-
       providers:
         kubernetesGateway:
           enabled: true
       gateway:
         listeners:
           web:
             namespacePolicy:
               from: All
   EOF
   ```

2. **Wait ~20–30 seconds for K3s to reconcile Traefik and install the Gateway API CRDs, then verify:**
   ```bash
   kubectl get crd gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io
   kubectl get gatewayclass
   ```
   _Checkpoint:_ Confirm `traefik` appears as an accepted `GatewayClass` (`ACCEPTED: True`).

#### 2.2 Creating a `Gateway` & Canary `HTTPRoute`

1. **Create `store-gateway-route.yaml`:**
   This configuration creates a `Gateway` listening on HTTP port `8000` (Traefik's internal `web` entrypoint) and attaches an `HTTPRoute` that:
   - Routes requests with header `X-Canary: true` **100% to `store-v2-svc`**.
   - Splits all other traffic **80% to `store-v1-svc`** and **20% to `store-v2-svc`**.

   ```yaml
   apiVersion: gateway.networking.k8s.io/v1
   kind: Gateway
   metadata:
     name: store-gateway
   spec:
     gatewayClassName: traefik
     listeners:
       - name: web
         protocol: HTTP
         port: 8000
         allowedRoutes:
           namespaces:
             from: Same
   ---
   apiVersion: gateway.networking.k8s.io/v1
   kind: HTTPRoute
   metadata:
     name: store-canary-route
   spec:
     parentRefs:
       - name: store-gateway
         sectionName: web
     hostnames:
       - "gateway.shop.local"
     rules:
       - matches:
           - headers:
               - name: X-Canary
                 value: "true"
         backendRefs:
           - name: store-v2-svc
             port: 80
       - matches:
           - path:
               type: PathPrefix
               value: /
         backendRefs:
           - name: store-v1-svc
             port: 80
             weight: 80
           - name: store-v2-svc
             port: 80
             weight: 20
   ```

2. **Apply and verify both `Gateway` and `HTTPRoute` report `Programmed: True` / `Accepted: True`:**

   ```bash
   kubectl apply -f store-gateway-route.yaml
   kubectl get gateway store-gateway
   kubectl get httproute store-canary-route
   ```

3. **Test header-based routing and weighted canary traffic splitting:**

   ```bash
   # Force v2 via header match
   curl -s -H "Host: gateway.shop.local" -H "X-Canary: true" http://localhost/

   # Observe ~80/20 weighted split across 10 requests
   for i in {1..10}; do
     curl -s -H "Host: gateway.shop.local" http://localhost/
   done
   ```

---

### 🚨 Part 3: Troubleshooting Broken Ingress & HTTPRoute

Create a file named `broken-routing.yaml` containing a broken `Ingress` and a broken `HTTPRoute`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: broken-admin-ingress
spec:
  ingressClassName: nginx
  rules:
    - host: admin.shop.local
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: store-v1-svc
                port:
                  number: 80
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: broken-gateway-route
spec:
  parentRefs:
    - name: nonexistent-gateway
  hostnames:
    - "broken.shop.local"
  rules:
    - matches:
        - path:
            type: PathPrefix
            value: /
      backendRefs:
        - name: store-v2-svc
          port: 80
```

1. **Apply `broken-routing.yaml`:**

   ```bash
   kubectl apply -f broken-routing.yaml
   ```

2. **Inspect why neither route works:**

   ```bash
   curl -i -H "Host: admin.shop.local" http://localhost/
   kubectl describe httproute broken-gateway-route
   ```

   _Checkpoint:_ `admin.shop.local` returns `404 Not Found` because `ingressClassName: nginx` does not exist on K3s, and `broken-gateway-route` reports `Accepted: False` (`NoMatchingParent`) because `nonexistent-gateway` does not exist.

3. **Your Debugging Tasks:**
   - **Task A (`broken-admin-ingress`):** Update `ingressClassName` from `nginx` to `traefik` so `curl -s -H "Host: admin.shop.local" http://localhost/` returns `Welcome to Store API v1 (Stable)`.
   - **Task B (`broken-gateway-route`):** Update `parentRefs.name` to `store-gateway` so `kubectl describe httproute broken-gateway-route` shows `Accepted: True` and `curl -s -H "Host: broken.shop.local" http://localhost/` returns `Welcome to Store API v2 (Canary)`.
