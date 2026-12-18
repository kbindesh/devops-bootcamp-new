#!/usr/bin/env bash
set -euo pipefail

NS="lab-storage"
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

echo "=== Verifying Broken Lab Fix (dynamic-data-pvc & stateful-web) ==="

check "PVC 'dynamic-data-pvc' requests 1Gi with ReadWriteOnce and local-path" \
  bash -c '[[ "$(kubectl get pvc dynamic-data-pvc -n "'"${NS}"'" -o jsonpath="{.spec.resources.requests.storage}:{.spec.accessModes[0]}:{.spec.storageClassName}")" == "1Gi:ReadWriteOnce:local-path" ]]'

check "PVC 'dynamic-data-pvc' is Bound" \
  bash -c '[[ "$(kubectl get pvc dynamic-data-pvc -n "'"${NS}"'" -o jsonpath="{.status.phase}")" == "Bound" ]]'

check "Deployment 'stateful-web' uses Recreate rollout strategy" \
  bash -c '[[ "$(kubectl get deploy stateful-web -n "'"${NS}"'" -o jsonpath="{.spec.strategy.type}")" == "Recreate" ]]'

check "Deployment 'stateful-web' references claim 'dynamic-data-pvc'" \
  bash -c '[[ "$(kubectl get deploy stateful-web -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.volumes[?(@.name==\"app-data\")].persistentVolumeClaim.claimName}")" == "dynamic-data-pvc" ]]'

check "Pod securityContext enforces runAsNonRoot, UID 1000, fsGroup 2000, and RuntimeDefault seccomp" \
  bash -c '[[ "$(kubectl get deploy stateful-web -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.securityContext.runAsNonRoot}:{.spec.template.spec.securityContext.runAsUser}:{.spec.template.spec.securityContext.fsGroup}:{.spec.template.spec.securityContext.seccompProfile.type}")" == "true:1000:2000:RuntimeDefault" ]]'

check "Container securityContext disables privilege escalation and drops ALL capabilities" \
  bash -c '[[ "$(kubectl get deploy stateful-web -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.containers[0].securityContext.allowPrivilegeEscalation}:{.spec.template.spec.containers[0].securityContext.capabilities.drop[0]}")" == "false:ALL" ]]'

check "Deployment 'stateful-web' is Available" \
  kubectl wait --for=condition=Available deployment/stateful-web -n "${NS}" --timeout=90s

check "Container wrote 'dynamic-ok' to /data/status.txt" \
  bash -c 'kubectl exec deploy/stateful-web -n "'"${NS}"'" -- grep -qx "dynamic-ok" /data/status.txt'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
