#!/usr/bin/env bash
set -euo pipefail

NS="payments"
OTHER_NS="orders"
USER_NAME="kabir"
GROUP_NAME="payments-oncall"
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

echo "=== Verifying Broken Lab Fix (payments-oncall Role & RoleBinding) ==="

check "RoleBinding binds Group '${GROUP_NAME}' to Role 'payments-oncall'" \
  bash -c '[[ "$(kubectl get rolebinding payments-oncall-binding -n "'"${NS}"'" -o jsonpath="{.subjects[0].kind}:{.subjects[0].name}:{.roleRef.kind}:{.roleRef.name}")" == "Group:'"${GROUP_NAME}"':Role:payments-oncall" ]]'

check "Group '${GROUP_NAME}' can get, list, and watch pods in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i get pods -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i list pods -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i watch pods -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' can get pods/log in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i get pods/log -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' can create pods/exec in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i create pods/exec -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' can get, list, and watch deployments.apps in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i get deployments.apps -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i list deployments.apps -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" && "$(kubectl auth can-i watch deployments.apps -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "yes" ]]'

check "Group '${GROUP_NAME}' is denied get and list on secrets in '${NS}'" \
  bash -c '[[ "$(kubectl auth can-i get secrets -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" && "$(kubectl auth can-i list secrets -n "'"${NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" ]]'

check "Group '${GROUP_NAME}' is denied list pods in '${OTHER_NS}'" \
  bash -c '[[ "$(kubectl auth can-i list pods -n "'"${OTHER_NS}"'" --as="'"${USER_NAME}"'" --as-group="'"${GROUP_NAME}"'")" == "no" ]]'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
