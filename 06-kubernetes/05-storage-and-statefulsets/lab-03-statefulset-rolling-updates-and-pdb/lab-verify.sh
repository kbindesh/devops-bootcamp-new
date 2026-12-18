#!/usr/bin/env bash
set -euo pipefail

NS="lab-rollout"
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

echo "=== Verifying Broken Lab Fix (quorum StatefulSet & quorum-pdb) ==="

check "StatefulSet 'quorum' uses RollingUpdate with partition 0" \
  bash -c '[[ "$(kubectl get sts quorum -n "'"${NS}"'" -o jsonpath="{.spec.updateStrategy.type}:{.spec.updateStrategy.rollingUpdate.partition}")" == "RollingUpdate:0" ]]'

check "StatefulSet 'quorum' rollout is complete (3/3 ready)" \
  kubectl rollout status statefulset/quorum -n "${NS}" --timeout=120s

check "Pod securityContext enforces runAsNonRoot, UID 1000, fsGroup 2000, and RuntimeDefault seccomp" \
  bash -c '[[ "$(kubectl get sts quorum -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.securityContext.runAsNonRoot}:{.spec.template.spec.securityContext.runAsUser}:{.spec.template.spec.securityContext.fsGroup}:{.spec.template.spec.securityContext.seccompProfile.type}")" == "true:1000:2000:RuntimeDefault" ]]'

check "Container securityContext disables privilege escalation and drops ALL capabilities" \
  bash -c '[[ "$(kubectl get sts quorum -n "'"${NS}"'" -o jsonpath="{.spec.template.spec.containers[0].securityContext.allowPrivilegeEscalation}:{.spec.template.spec.containers[0].securityContext.capabilities.drop[0]}")" == "false:ALL" ]]'

check "All three quorum Pods wrote 'v2' to /var/lib/quorum/version.txt" \
  bash -c '[[ "$(kubectl exec quorum-0 -n "'"${NS}"'" -- cat /var/lib/quorum/version.txt)" == "v2" && "$(kubectl exec quorum-1 -n "'"${NS}"'" -- cat /var/lib/quorum/version.txt)" == "v2" && "$(kubectl exec quorum-2 -n "'"${NS}"'" -- cat /var/lib/quorum/version.txt)" == "v2" ]]'

check "PDB 'quorum-pdb' selects app=quorum with minAvailable=2" \
  bash -c '[[ "$(kubectl get pdb quorum-pdb -n "'"${NS}"'" -o jsonpath="{.spec.selector.matchLabels.app}:{.spec.minAvailable}")" == "quorum:2" ]]'

check "PDB 'quorum-pdb' tracks 3 healthy Pods and allows 1 disruption" \
  bash -c '[[ "$(kubectl get pdb quorum-pdb -n "'"${NS}"'" -o jsonpath="{.status.currentHealthy}:{.status.disruptionsAllowed}")" == "3:1" ]]'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
