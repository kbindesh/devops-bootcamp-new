# ☸️ Module 06: Kubernetes & Container Orchestration (Hands-On Lab Guide)

Welcome to the **Kubernetes** module of the DevOps Bootcamp! You will bootstrap a lightweight Kubernetes cluster (**k3s**) on an **Amazon EC2 Ubuntu 24.04 LTS** instance and progress through Pods, Namespaces, Observability, Deployments, Health Probes, Autoscaling, Services, Ingress, ConfigMaps, Secrets, Persistent Volumes, StatefulSets, User Authentication & RBAC, and Helm packaging.

---

## 📋 EC2 Host Prerequisites

- **Cloud Instance:** Amazon EC2 running **Ubuntu Server 24.04 LTS (Noble Numbat)** (`t3.medium` — 2 vCPU, 4 GB RAM, 30 GB gp3 EBS root volume)
- **EC2 Security Group Inbound Rules:**
  - `SSH` — TCP `22` (Source: Your IP)
  - `HTTP / HTTPS` — TCP `80`, `443` (Source: `0.0.0.0/0` for Traefik Ingress labs)
  - `Custom TCP (NodePorts)` — TCP `30000-32767` (Source: `0.0.0.0/0` for NodePort service labs)

### ⚡ Quick Start (Sparse Checkout on EC2)

```bash
git clone --filter=blob:none --sparse https://github.com<your-org>/devops-bootcamp.git
cd devops-bootcamp
git sparse-checkout set 06-kubernetes
cd 06-kubernetes
chmod +x scripts/*.sh capstone/*.sh
```

Begin with **[01-cluster-setup-and-pods](./01-cluster-setup-and-pods)** to install k3s and Helm, or run `./scripts/check-cluster.sh` if k3s is already installed.

---

## ⏱️ Lab Schedule & Section Index

| Section      | Directory                                                        | Labs Included                                                                                                                   | Key Concepts Covered                                                                                                                    |
| :----------- | :--------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------- |
| **01**       | [`01-cluster-setup-and-pods`](./01-cluster-setup-and-pods)       | `lab-01-setup-k3s-ubuntu24`<br>`lab-02-pods-and-debugging`<br>`lab-03-namespaces-and-quotas`<br>`lab-04-monitoring-and-logging` | k3s + Helm setup on Ubuntu 24.04, Pods, Namespaces, `ResourceQuota`, `kubectl top`, sidecar logs & crash debugging                      |
| **02**       | [`02-workloads-and-probes`](./02-workloads-and-probes)           | `lab-01-deployments-rollouts`<br>`lab-02-readiness-liveness-probes`<br>`lab-03-hpa-autoscaling`                                 | Replicas, rolling updates & rollbacks, `readinessProbe`, `livenessProbe`, `startupProbe`, HorizontalPodAutoscaler                       |
| **03**       | [`03-networking-and-ingress`](./03-networking-and-ingress)       | `lab-01-services-clusterip-nodeport`<br>`lab-02-ingress-routing`                                                                | ClusterIP, NodePort, CoreDNS service discovery, Traefik Ingress path-based routing                                                      |
| **04**       | [`04-configuration-and-secrets`](./04-configuration-and-secrets) | `lab-01-configmaps`<br>`lab-02-secrets`                                                                                         | Decoupling configuration, mounting `nginx.conf` via ConfigMap, injecting `Secret` credentials                                           |
| **05**       | [`05-storage-and-statefulsets`](./05-storage-and-statefulsets)   | `lab-01-pv-pvc`<br>`lab-02-statefulset-postgres`                                                                                | Dynamic `PersistentVolumeClaim` (`local-path`), Headless Services, `StatefulSet` (`db-0`, `db-1`)                                       |
| **06**       | [`06-authentication-and-rbac`](./06-authentication-and-rbac)     | `lab-01-user-auth-and-kubeconfig`<br>`lab-02-serviceaccounts-and-tokens`<br>`lab-03-roles-and-rolebindings`                     | X.509 client certs, custom `.kube/config` contexts, `ServiceAccount` tokens, `Role`, `ClusterRole`, `RoleBinding`, `kubectl auth can-i` |
| **07**       | [`07-packaging-with-helm`](./07-packaging-with-helm)             | `lab-01-custom-helm-chart`<br>`lab-02-deploying-community-charts`                                                               | Building custom Helm charts (`Chart.yaml`, `values.yaml`, `templates/`), `helm upgrade`, `helm rollback`                                |
| **Capstone** | [`capstone`](./capstone)                                         | `broken-manifests`                                                                                                              | Troubleshooting a broken 3-tier Kubernetes deployment (Services, Probes, Secrets, RBAC, PVCs)                                           |

---

## 🗂️ Module Directory Structure

```text
06-kubernetes/
├── README.md
├── scripts/
│   ├── install-k3s-ubuntu24.sh               # Installs k3s + kubectl + Helm on Ubuntu 24.04 EC2
│   ├── check-cluster.sh                      # Verifies node Ready state, CoreDNS, Metrics Server, & ports
│   └── reset-cluster.sh                      # Cleans up non-system namespaces/resources between sections
├── 01-cluster-setup-and-pods/
│   ├── lab-01-setup-k3s-ubuntu24/
│   ├── lab-02-pods-and-debugging/
│   ├── lab-03-namespaces-and-quotas/
│   └── lab-04-monitoring-and-logging/
├── 02-workloads-and-probes/
│   ├── lab-01-deployments-rollouts/
│   ├── lab-02-readiness-liveness-probes/
│   └── lab-03-hpa-autoscaling/
├── 03-networking-and-ingress/
│   ├── lab-01-services-clusterip-nodeport/
│   └── lab-02-ingress-routing/
├── 04-configuration-and-secrets/
│   ├── lab-01-configmaps/
│   └── lab-02-secrets/
├── 05-storage-and-statefulsets/
│   ├── lab-01-pv-pvc/
│   └── lab-02-statefulset-postgres/
├── 06-authentication-and-rbac/
│   ├── lab-01-user-auth-and-kubeconfig/
│   ├── lab-02-serviceaccounts-and-tokens/
│   └── lab-03-roles-and-rolebindings/
├── 07-packaging-with-helm/
│   ├── lab-01-custom-helm-chart/
│   └── lab-02-deploying-community-charts/
└── capstone/
    ├── broken-manifests/
    ├── validate-k8s-capstone.sh
    └── README.md
```

---

## 🧹 Resetting Your Cluster Between Sections

Run the cleanup script between sections to delete student namespaces (`dev`, `prod`, `capstone`) and leftover `default` workloads while preserving `kube-system` components:

```bash
./scripts/reset-cluster.sh
```

---

## 🛠️ Essential `kubectl` & `helm` Cheat Sheet

| Action                                               | Command                                                               |
| :--------------------------------------------------- | :-------------------------------------------------------------------- |
| Apply a manifest or directory                        | `kubectl apply -f deployment.yaml`                                    |
| Switch default namespace for current context         | `kubectl config set-context --current --namespace=dev`                |
| Switch `kubeconfig` context                          | `kubectl config use-context alice-dev-context`                        |
| Stream Pod logs (or previous crashed container logs) | `kubectl logs -f <pod-name>` / `kubectl logs <pod-name> --previous`   |
| Check RBAC permissions for a user or ServiceAccount  | `kubectl auth can-i list pods --as=alice -n dev`                      |
| Lint and render a Helm chart locally                 | `helm lint ./my-webapp-chart && helm template demo ./my-webapp-chart` |
| Install or upgrade a Helm release                    | `helm upgrade --install my-app ./my-webapp-chart -f values.yaml`      |
| Roll back a failed Helm release                      | `helm rollback my-app 1`                                              |

---

## 🎯 Capstone Acceptance Criteria

During the **Capstone (`capstone/`)**, you will diagnose and repair a broken 3-tier Kubernetes deployment on your EC2 cluster. Your solution is complete when:

1. All Pods (`frontend`, `backend`, `postgres`) reach `Running` and `1/1 Ready` status inside the `capstone` namespace.
2. Least-privilege RBAC (`ServiceAccount`, `Role`, `RoleBinding`) is properly configured for the backend workload.
3. Frontend traffic routes cleanly to the backend API and persists records to PostgreSQL across Pod deletions.
4. Running `./capstone/validate-k8s-capstone.sh` passes all automated checks.
