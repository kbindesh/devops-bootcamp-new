#!/usr/bin/env bash
set -euo pipefail

NS="lab-auth"
KCFG="/tmp/auth-lab/team.kubeconfig"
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

echo "=== Verifying Broken Lab Fix (${KCFG}) ==="

check "Kubeconfig '${KCFG}' exists with 0600 permissions" \
  bash -c '[[ "$(stat -c %a "'"${KCFG}"'")" == "600" ]]'

check "current-context is 'oncall@k3s-lab'" \
  bash -c '[[ "$(kubectl --kubeconfig="'"${KCFG}"'" config current-context)" == "oncall@k3s-lab" ]]'

check "Cluster server is https://127.0.0.1:6443 with embedded CA and no insecure-skip-tls-verify" \
  bash -c 'SRV="$(kubectl --kubeconfig="'"${KCFG}"'" config view --minify --raw -o jsonpath="{.clusters[0].cluster.server}")" && CA="$(kubectl --kubeconfig="'"${KCFG}"'" config view --minify --raw -o jsonpath="{.clusters[0].cluster.certificate-authority-data}")" && INSEC="$(kubectl --kubeconfig="'"${KCFG}"'" config view --minify --raw -o jsonpath="{.clusters[0].cluster.insecure-skip-tls-verify}")" && [[ "${SRV}" == "https://127.0.0.1:6443" && -n "${CA}" && "${INSEC}" != "true" ]]'

check "Kubeconfig authenticates as 'system:serviceaccount:${NS}:oncall-sa'" \
  bash -c 'kubectl --kubeconfig="'"${KCFG}"'" auth whoami -o json | grep -q "\"system:serviceaccount:${NS}:oncall-sa\""'

check "Identity 'oncall-sa' can list Pods in '${NS}'" \
  bash -c '[[ "$(kubectl --kubeconfig="'"${KCFG}"'" auth can-i list pods -n "'"${NS}"'")" == "yes" ]]'

check "Identity 'oncall-sa' is denied delete on Pods in '${NS}'" \
  bash -c '[[ "$(kubectl --kubeconfig="'"${KCFG}"'" auth can-i delete pods -n "'"${NS}"'")" == "no" ]]'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
