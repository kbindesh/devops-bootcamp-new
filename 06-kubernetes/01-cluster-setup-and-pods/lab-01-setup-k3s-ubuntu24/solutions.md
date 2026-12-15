# Lab 01: Knowledge Check & Challenge Solutions

> **Module:** `06-kubernetes`  
> **Topic:** `01-cluster-setup-and-pods`  
> **Lab:** `lab-01-setup-k3s-ubuntu24`

This document provides the step-by-step commands and expected outputs for the **Knowledge Check & Validation Challenge** in [`README.md`](./README.md).

---

## Task 1: Identify the `traefik` Namespace

Run the following command to list all Pods across every namespace in the cluster:

```bash
kubectl get pods -A
```

### Expected Output

```text
NAMESPACE     NAME                                      READY   STATUS      RESTARTS   AGE
kube-system   coredns-576bfc4dc7-xxxxx                  1/1     Running     0          15m
kube-system   helm-install-traefik-crd-xxxxx            0/1     Completed   0          15m
kube-system   helm-install-traefik-xxxxx                0/1     Completed   0          15m
kube-system   local-path-provisioner-6795b5f9d8-xxxxx   1/1     Running     0          15m
kube-system   metrics-server-557ff575fb-xxxxx           1/1     Running     0          15m
kube-system   svclb-traefik-xxxxxxxx-xxxxx              2/2     Running     0          14m
kube-system   traefik-5fb479b77-xxxxx                   1/1     Running     0          14m
```

> **Answer:** The `traefik` Ingress controller Pod runs in the **`kube-system`** namespace.

---

## Task 2: Deploy the `redis-cache` Pod

Apply the provided challenge manifest to create the `redis-cache` Pod:

```bash
kubectl apply -f manifests/redis-challenge.yaml
```

### Expected Output

```text
pod/redis-cache created
```

Verify that the Pod reaches the `Running` state:

```bash
kubectl get pod redis-cache
```

### Expected Output

```text
NAME          READY   STATUS    RESTARTS   AGE
redis-cache   1/1     Running   0          12s
```

_(Alternative Imperative Approach)_ If you created the Pod without the YAML file, the equivalent command is:

```bash
kubectl run redis-cache --image=redis:7-alpine --port=6379 --labels="app=cache,tier=backend,env=bootcamp"
```

---

## Task 3: Execute `redis-cli ping` Inside the Container

Use `kubectl exec` to run `redis-cli ping` inside the running `redis-cache` container:

```bash
kubectl exec -it redis-cache -- redis-cli ping
```

### Expected Output

```text
PONG
```

---

## Task 4: Clean Up the `redis-cache` Pod

Delete the Pod using the manifest file (or by resource name):

```bash
kubectl delete -f manifests/redis-challenge.yaml
```

### Expected Output

```text
pod "redis-cache" deleted
```

Confirm no Pods remain in the `default` namespace:

```bash
kubectl get pods
```

### Expected Output

```text
No resources found in default namespace.
```
