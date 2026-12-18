#!/usr/bin/env bash
set -euo pipefail

NS="lab-sa"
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

echo "=== Verifying Broken Lab Fix (release-watcher-sa, public-ui, release-watcher) ==="

check "ServiceAccount 'release-watcher-sa' sets automountServiceAccountToken: false" \
  bash -c '[[ "$(kubectl get sa release-watcher-sa -n "'"${NS}"'" -o jsonpath="{.automountServiceAccountToken}")" == "false" ]]'

check "RoleBinding 'release-watcher-binding' binds ServiceAccount 'release-watcher-sa' to Role 'release-reader'" \
  bash -c '[[ "$(kubectl get rolebinding release-watcher-binding -n "'"${NS}"'" -o jsonpath="{.subjects[0].kind}:{.subjects[0].name}:{.roleRef.kind}:{.roleRef.name}")" == "ServiceAccount:release-watcher-sa:Role:release-reader" ]]'

check "Pod 'public-ui' is Ready and has no auto-mounted ServiceAccount token" \
  bash -c 'kubectl wait --for=condition=Ready pod/public-ui -n "'"${NS}"'" --timeout=60s && kubectl exec public-ui -n "'"${NS}"'" -- test ! -e /var/run/secrets/kubernetes.io/serviceaccount/token'

check "Pod 'release-watcher' is Ready and uses 'release-watcher-sa'" \
  bash -c 'kubectl wait --for=condition=Ready pod/release-watcher -n "'"${NS}"'" --timeout=60s && [[ "$(kubectl get pod release-watcher -n "'"${NS}"'" -o jsonpath="{.spec.serviceAccountName}")" == "release-watcher-sa" ]]'

check "Projected token uses audience https://cluster.local and expirationSeconds 3600" \
  bash -c '[[ "$(kubectl get pod release-watcher -n "'"${NS}"'" -o jsonpath="{.spec.volumes[?(@.name==\"api-token\")].projected.sources[0].serviceAccountToken.audience}:{.spec.volumes[?(@.name==\"api-token\")].projected.sources[0].serviceAccountToken.expirationSeconds}")" == "https://cluster.local" ]]'

check "Pod and container securityContext enforce non-root UID 1000, fsGroup 2000, RuntimeDefault, and drop ALL" \
  bash -c '[[ "$(kubectl get pod release-watcher -n "'"${NS}"'" -o jsonpath="{.spec.securityContext.runAsNonRoot}:{.spec.securityContext.runAsUser}:{.spec.securityContext.fsGroup}:{.spec.securityContext.seccompProfile.type}:{.spec.containers[0].securityContext.allowPrivilegeEscalation}:{.spec.containers[0].securityContext.capabilities.drop[0]}")" == "true:1000:2000:RuntimeDefault:false:ALL" ]]'

check "In-cluster API call from 'release-watcher' succeeds with projected token" \
  bash -c 'kubectl exec release-watcher -n "'"${NS}"'" -- sh -c "TOKEN=\$(cat /var/run/secrets/tokens/api-token); wget -qO- --ca-certificate=/var/run/secrets/tokens/ca.crt --header=\"Authorization: Bearer \${TOKEN}\" https://default.svc'"${NS}"'/configmaps | grep -q ConfigMapList"'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
