# Lab 06: Privilege Escalation Guardrails, RBAC Auditing, and ValidatingAdmissionPolicy

> **Module:** `06-kubernetes/06-authentication-and-rbac/lab-06-privilege-escalation-guardrails-and-rbac-auditing`  
> **Cluster:** Single-node K3s on Ubuntu 24.04 LTS (AWS EC2)  
> **Namespace:** `prod-apps`

## Lab Description

In this hands-on lab, you audit and close real Kubernetes privilege-escalation paths on single-node K3s (Ubuntu 24.04 EC2). You test how Kubernetes blocks ordinary `create`/`update` on `roles` and `rolebindings` unless the caller already holds the target permissions—and how verbs like `bind`, `escalate`, and `impersonate` bypass that protection. You then pair least-privilege RBAC with a CEL-based `ValidatingAdmissionPolicy` (`admissionregistration.k8s.io/v1`) to reject `privileged: true` and `hostPath` Pods that RBAC alone cannot inspect. Finally, you remediate a broken CI/CD deployer role and admission guardrail challenge verified by `lab-verify.sh`.

## Concepts Overview

RBAC evaluates **which API verb and resource** a caller invokes, not the security fields inside a Pod specification. Production clusters combine RBAC anti-escalation rules with admission-layer policy:

| Control                                                     | Risk When Misconfigured                                                               | Hardened Production Rule                                     |
| :---------------------------------------------------------- | :------------------------------------------------------------------------------------ | :----------------------------------------------------------- |
| **`bind` on `rolebindings` / `clusterrolebindings`**        | Caller can bind themselves to `cluster-admin` without holding its rules               | Never grant `bind`; pre-create bindings via GitOps           |
| **`escalate` on `roles` / `clusterroles`**                  | Caller can add wildcard `*` rules to a role they edit                                 | Omit `escalate`; restrict role edits to platform admins      |
| **`impersonate` on `users` / `groups` / `serviceaccounts`** | Caller can act as `system:masters` using `--as` / `--as-group`                        | Restrict strictly to audited proxy/auth components           |
| **`ValidatingAdmissionPolicy` (CEL)**                       | RBAC allows `create pods`, letting a deployer launch `privileged: true` or `hostPath` | Enforce Pod field constraints in-process via CEL expressions |

> **RBAC vs. Admission:** Even a namespace-scoped deployer that legitimately needs `create` on `deployments` in `prod-apps` can mount host filesystems or run privileged containers unless admission control (`PodSecurity` labels or `ValidatingAdmissionPolicy`) inspects the Pod payload.

## Architecture

```text
[CI/CD Identity: system:serviceaccount:prod-apps:ci-deployer]
  |
  v
[1. RBAC Layer: Role ci-deployer-role + RoleBinding ci-deployer-binding]
  +--> Allowed: get, list, watch, create, update, patch on deployments (apiGroups: ["apps"])
  +--> Allowed: get, list, watch on pods (apiGroups: [""])
  +--> Blocked: bind, escalate, impersonate, and wildcard ("*") verbs/resources
  |
  v
[2. Admission Layer: ValidatingAdmissionPolicy deny-unsafe-pods]
  +--> Bound to namespace: prod-apps (via ValidatingAdmissionPolicyBinding)
  +--> CEL check 1: reject containers with securityContext.privileged == true
  +--> CEL check 2: reject Pods declaring any volume with hostPath
  |
  v
[Result in prod-apps] ---> Safe Deployment admitted | Privileged / hostPath Pod denied
```

### How the Diagram Flows

- **RBAC anti-escalation layer (`ci-deployer-role`):** Grants only Deployment rollouts (`apps`) and Pod status reads (`""`). Removing `bind`, `escalate`, `impersonate`, and `*` stops the ServiceAccount from minting higher privileges.
- **CEL admission layer (`deny-unsafe-pods`):** Runs inside `kube-apiserver` without external webhook pods. `ValidatingAdmissionPolicyBinding` scopes enforcement specifically to namespaces labeled `env: prod` (`prod-apps`).
- **Challenge path (`ci-deployer` & `deny-unsafe-pods`):** Closes an active escalation chain (`bind`, `escalate`, `impersonate`, and wildcard rules) and activates the missing `ValidatingAdmissionPolicy` + binding on `prod-apps`.

## Directory Layout

Working concept manifests live in `manifests/`. Fixed solution manifests for the broken lab live in `solutions/` without serial-number prefixes.

```text
06-kubernetes/06-authentication-and-rbac/lab-06-privilege-escalation-guardrails-and-rbac-auditing/
├── README.md
├── lab-verify.sh
├── manifests/
│   ├── 01-namespace.yaml
│   ├── 02-demo-escalation-audit.yaml
│   └── 03-broken-ci-guardrails.yaml
└── solutions/
    └── ci-guardrails.yaml
```

## Prerequisites (Ubuntu 24.04 EC2 + K3s)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
kubectl api-resources --api-group=admissionregistration.k8s.io | grep validatingadmission
```

## Guided Explanations & Demos

### 1. Namespace Setup (`manifests/01-namespace.yaml`)

```bash
kubectl apply -f manifests/01-namespace.yaml
kubectl get namespace prod-apps --show-labels
```

### 2. Audit Built-In Anti-Escalation vs. `bind` / `impersonate` (`manifests/02-demo-escalation-audit.yaml`)

Apply two contrasting identities: `safe-editor` (no `escalate`/`bind`) and `risky-helper` (granted `impersonate` on `groups`):

```bash
kubectl apply -f manifests/02-demo-escalation-audit.yaml

# safe-editor cannot create a Role granting secrets access it does not already hold
kubectl auth can-i escalate roles -n prod-apps --as=system:serviceaccount:prod-apps:safe-editor

# risky-helper can impersonate groups and execute cluster-admin requests
kubectl auth can-i impersonate groups --as=system:serviceaccount:prod-apps:risky-helper
kubectl auth can-i delete nodes \
  --as=system:serviceaccount:prod-apps:risky-helper \
  --as-group=system:masters
```

Audit all `RoleBinding` and `ClusterRoleBinding` objects referencing `system:authenticated` or `system:unauthenticated`:

```bash
kubectl get clusterrolebindings,rolebindings -A -o jsonpath='{range .items[*]}{.kind}{"\t"}{.metadata.namespace}{"\t"}{.metadata.name}{"\t"}{.subjects[*].name}{"\n"}{end}' \

  | grep -E 'system:(authenticated|unauthenticated)' || true
```

## Broken Lab Challenge: Lock Down `ci-deployer` and Enforce CEL Guardrails (`manifests/03-broken-ci-guardrails.yaml`)

Apply the broken CI/CD deployer manifest:

```bash
kubectl apply -f manifests/03-broken-ci-guardrails.yaml
kubectl auth can-i bind clusterrolebindings --as=system:serviceaccount:prod-apps:ci-deployer
kubectl auth can-i escalate roles -n prod-apps --as=system:serviceaccount:prod-apps:ci-deployer
kubectl auth can-i impersonate serviceaccounts -n prod-apps --as=system:serviceaccount:prod-apps:ci-deployer
```

Fix `manifests/03-broken-ci-guardrails.yaml` (removing any stale `ClusterRoleBinding` named `ci-deployer-cluster-escalation`) so that:

1. `ServiceAccount` `ci-deployer` in `prod-apps` sets `automountServiceAccountToken: false`.
2. `Role` `ci-deployer-role` in `prod-apps` grants only:
   - `get`, `list`, `watch`, `create`, `update`, `patch` on `deployments` (`apiGroups: ["apps"]`)
   - `get`, `list`, `watch` on `pods` (`apiGroups: [""]`)
   - No `bind`, `escalate`, `impersonate`, or wildcard `*` rules.
3. `RoleBinding` `ci-deployer-binding` in `prod-apps` binds `ServiceAccount` `ci-deployer` to `Role` `ci-deployer-role`.
4. `ValidatingAdmissionPolicy` `deny-unsafe-pods` (`failurePolicy: Fail`, matching `pods` on `CREATE` and `UPDATE`) denies:
   - Any container with `securityContext.privileged == true`
   - Any Pod volume with `hostPath` set.
5. `ValidatingAdmissionPolicyBinding` `deny-unsafe-pods-binding` enforces `policyName: deny-unsafe-pods` with `validationActions: [Deny]` on namespaces matching label `env: prod`.

> **Tip:** Compare against `solutions/ci-guardrails.yaml` if you get stuck.

Run the verification script once fixed:

```bash
chmod +x lab-verify.sh
./lab-verify.sh
```

## Cleanup

```bash
kubectl delete validatingadmissionpolicybinding deny-unsafe-pods-binding --ignore-not-found
kubectl delete validatingadmissionpolicy deny-unsafe-pods --ignore-not-found
kubectl delete clusterrolebinding risky-impersonator-binding ci-deployer-cluster-escalation --ignore-not-found
kubectl delete clusterrole risky-impersonator --ignore-not-found
kubectl delete namespace prod-apps
```
