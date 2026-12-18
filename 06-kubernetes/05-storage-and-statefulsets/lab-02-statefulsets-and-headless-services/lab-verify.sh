#!/usr/bin/env bash
set -euo pipefail

NS="lab-stateful"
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

echo "=== Verifying Broken Lab Fix (ledger-headless & ledger StatefulSet) ==="

check "Service 'ledger-headless' is headless (clusterIP: None)" \
  bash -c '[[ "$(kubectl get svc ledger-headless -n "'"${NS}"'" -o jsonpath="{.spec.clusterIP}")" == "None" ]]'

check "StatefulSet 'ledger' sets serviceName to 'ledger-headless'" \
  bash -c '[[ "$(kubectl get sts ledger -n "'"${NS}"'" -o jsonpath="{.spec.serviceName}")" == "ledger-headless" ]]'

check "StatefulSet 'ledger' rollout is complete (2/2 ready)" \
  kubectl rollout status statefulset/ledger -n "${NS}" --timeout=120s

check "Per-ordinal PVCs 'ledger-data-ledger-0' and 'ledger-data-ledger-1' are Bound with local-path" \
  bash -c '[[ "$(kubectl get pvc ledger-data-ledger-0 -n "'"${NS}"'" -o jsonpath="{.status.phase}:{.spec.storageClassName}")" == "Bound:local-path" && "$(kubectl get pvc ledger-data-ledger-1 -n "'"${NS}"'" -o jsonpath="{.status.phase}:{.spec.storageClassName}")" == "Bound:local-path" ]]'

check "Pod securityContext enforces runAsNonRoot, UID 1000, fsGroup 2000, and RuntimeDefault seccomp" \
  bash -c '[[ "$(kubectl get sts ledger -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.securityContext.runAsNonRoot}:{.spec.template.spec.securityContext.runAsUser}:{.spec.template.spec.securityContext.fsGroup}:{.spec.template.spec.securityContext.seccompProfile.type}")" == "true:1000:2000:RuntimeDefault" ]]'

check "Container securityContext disables privilege escalation and drops ALL capabilities" \
  bash -c '[[ "$(kubectl get sts ledger -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.containers[0].securityContext.allowPrivilegeEscalation}:{.spec.template.spec.containers[0].securityContext.capabilities.drop[0]}")" == "false:ALL" ]]'

check "Ordinal Pods wrote their own hostname to /var/lib/ledger/node.id" \
  bash -c '[[ "$(kubectl exec ledger-0 -n "'"${NS}"'" -- cat /var/lib/ledger/node.id)" == "ledger-0" && "$(kubectl exec ledger-1 -n "'"${NS}"'" -- cat /var/lib/ledger/node.id)" == "ledger-1" ]]'

check "Headless DNS resolves ledger-1.ledger-headless.${NS}.svc.cluster.local from ledger-0" \
  kubectl exec ledger-0 -n "${NS}" -- nslookup "ledger-1.ledger-headless.${NS}.svc.cluster.local"

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
