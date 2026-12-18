#!/usr/bin/env bash
set -euo pipefail

NS="lab-pki"
KCFG="/tmp/pki-lab/contractor.kubeconfig"
CRT="/tmp/pki-lab/devon.crt"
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

echo "=== Verifying Broken Lab Fix (contractor-csr & contractor.kubeconfig) ==="

check "CSR 'contractor-csr' uses signerName kubernetes.io/kube-apiserver-client and client auth usage" \
  bash -c '[[ "$(kubectl get csr contractor-csr -o jsonpath="{.spec.signerName}:{.spec.usages}:{.spec.expirationSeconds}")" == "kubernetes.io/kube-apiserver-client:client auth:86400" ]]'

check "CSR 'contractor-csr' is Approved and Issued" \
  bash -c 'COND="$(kubectl get csr contractor-csr -o jsonpath="{.status.conditions[*].type}")" && [[ "${COND}" == *"Approved"* && -n "$(kubectl get csr contractor-csr -o jsonpath="{.status.certificate}")" ]]'

check "Certificate '${CRT}' contains CN=devon and O=auditors" \
  bash -c 'SUBJ="$(openssl x509 -in "'"${CRT}"'" -noout -subject)" && [[ "${SUBJ}" == *"CN = devon"* || "${SUBJ}" == *"CN=devon"* ]] && [[ "${SUBJ}" == *"O = auditors"* || "${SUBJ}" == *"O=auditors"* ]]'

check "Kubeconfig '${KCFG}' exists with 0600 permissions" \
  bash -c '[[ "$(stat -c %a "'"${KCFG}"'")" == "600" ]]'

check "Kubeconfig authenticates as user 'devon' in group 'auditors'" \
  bash -c 'WHO="$(kubectl --kubeconfig="'"${KCFG}"'" auth whoami -o json)" && echo "${WHO}" | grep -q "\"devon\"" && echo "${WHO}" | grep -q "\"auditors\""'

check "Contractor 'devon' can list ConfigMaps in '${NS}'" \
  bash -c '[[ "$(kubectl --kubeconfig="'"${KCFG}"'" auth can-i list configmaps -n "'"${NS}"'")" == "yes" ]]'

check "Contractor 'devon' is denied get on Secrets in '${NS}'" \
  bash -c '[[ "$(kubectl --kubeconfig="'"${KCFG}"'" auth can-i get secrets -n "'"${NS}"'")" == "no" ]]'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
