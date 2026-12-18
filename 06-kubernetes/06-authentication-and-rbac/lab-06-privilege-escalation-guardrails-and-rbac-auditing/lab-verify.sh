#!/usr/bin/env bash
set -euo pipefail

NS="prod-apps"
SA="system:serviceaccount:${NS}:ci-deployer"
PASS=0
FAIL=0

if [[ -z "${KUBECONFIG:-}" && -r /etc/rancher/k3s/k3s.yaml ]]; then
  export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
fi

check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "[PASS] ${label}"
    PASS=$((PASS + 1))
  else
    echo "[FAIL] ${label}"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== Verifying Broken Lab Fix (ci-deployer RBAC & deny-unsafe-pods Policy) ==="

check "ServiceAccount 'ci-deployer' disables automountServiceAccountToken" \
  bash -c '[[ "$(kubectl get sa ci-deployer -n "'"${NS}"'" -o jsonpath="{.automountServiceAccountToken}")" == "false" ]]'

check "ClusterRoleBinding 'ci-deployer-cluster-escalation' has been removed" \
  bash -c '! kubectl get clusterrolebinding ci-deployer-cluster-escalation >/dev/null 2>&1'

check "ci-deployer can create and patch deployments.apps and list pods in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i create deployments.apps -n "'"${NS}"'" --as="'"${SA}"'")" == "yes" && "$(kubectl auth can-i patch deployments.apps -n "'"${NS}"'" --as="'"${SA}"'")" == "yes" && "$(kubectl auth can-i list pods -n "'"${NS}"'" --as="'"${SA}"'")" == "yes" ]]'

check "ci-deployer is denied escalate, bind, impersonate, and secrets access" \
  bash -c '[[ "$(kubectl auth can-i escalate roles -n "'"${NS}"'" --as="'"${SA}"'")" == "no" && "$(kubectl auth can-i bind rolebindings -n "'"${NS}"'" --as="'"${SA}"'")" == "no" && "$(kubectl auth can-i impersonate serviceaccounts -n "'"${NS}"'" --as="'"${SA}"'")" == "no" && "$(kubectl auth can-i get secrets -n "'"${NS}"'" --as="'"${SA}"'")" == "no" ]]'

check "ValidatingAdmissionPolicy 'deny-unsafe-pods' rejects privileged Pods in '${NS}'" \
  bash -c '! kubectl apply --dry-run=server -f - >/dev/null 2>&1 <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: test-privileged
  namespace: ${NS}
spec:
  containers:
    - name: c
      image: busybox:1.36
      securityContext:
        privileged: true
EOF'

check "ValidatingAdmissionPolicy 'deny-unsafe-pods' rejects hostPath Pods in '${NS}'" \
  bash -c '! kubectl apply --dry-run=server -f - >/dev/null 2>&1 <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: test-hostpath
  namespace: ${NS}
spec:
  containers:
    - name: c
      image: busybox:1.36
  volumes:
    - name: host
      hostPath:
        path: /etc
EOF'

check "ValidatingAdmissionPolicy 'deny-unsafe-pods' admits hardened non-root Pods in '${NS}'" \
  bash -c 'kubectl apply --dry-run=server -f - >/dev/null 2>&1 <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: test-safe
  namespace: ${NS}
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
    - name: c
      image: busybox:1.36
      securityContext:
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
