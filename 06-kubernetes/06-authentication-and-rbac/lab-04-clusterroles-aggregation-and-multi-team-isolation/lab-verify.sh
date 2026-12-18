#!/usr/bin/env bash
set -euo pipefail

USER_NAME="meera"
GROUP_NAME="platform-auditors"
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

echo "=== Verifying Broken Lab Fix (platform-auditors ClusterRole & Multi-Team Isolation) ==="

check "No leftover ClusterRoleBinding named 'platform-auditors-alpha-secrets'" \
  bash -c '! kubectl get clusterrolebinding platform-auditors-alpha-secrets >/dev/null 2>&1'

check "RoleBinding 'platform-auditors-alpha-secrets' exists in 'team-alpha' referencing ClusterRole 'team-secret-reader'" \
  bash -c '[[ "$(kubectl get rolebinding platform-auditors-alpha-secrets -n team-alpha -o jsonpath="{.subjects[0].kind}:{.subjects[0].name}:{.roleRef.kind}:{.roleRef.name}")" == "Group:'"${GROUP_NAME}"':ClusterRole:team-secret-reader" ]]'

check "Group '${GROUP_NAME}' can get and list persistentvolumes and nodes cluster-wide" \
  bash -c '[[ "$(kubectl auth can-i list persistentvolumes --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i get persistentvolumes --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i list nodes --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i get nodes --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' can get nonResourceURLs /healthz and /metrics" \
  bash -c '[[ "$(kubectl auth can-i get /healthz --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i get /metrics --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' can get and list secrets in 'team-alpha'" \
  bash -c '[[ "$(kubectl auth can-i get secrets -n team-alpha --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i list secrets -n team-alpha --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' is denied get and list secrets in 'team-beta' and 'default'" \
  bash -c '[[ "$(kubectl auth can-i list secrets -n team-beta --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" && "$(kubectl auth can-i get secrets -n team-beta --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" && "$(kubectl auth can-i list secrets -n default --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" ]]'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]

