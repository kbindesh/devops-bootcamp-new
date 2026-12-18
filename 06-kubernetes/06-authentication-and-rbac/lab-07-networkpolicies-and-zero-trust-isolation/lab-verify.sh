#!/usr/bin/env bash
set -euo pipefail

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

echo "=== Verifying Broken Lab Fix (payments NetworkPolicies) ==="

check "Ingress policy 'allow-postgres-from-api' combines namespaceSelector and podSelector in one AND peer" \
  bash -c 'COUNT="$(kubectl get netpol allow-postgres-from-api -n payments -o jsonpath="{.spec.ingress[0].from}" | grep -o "podSelector" | wc -l)" && NS="$(kubectl get netpol allow-postgres-from-api -n payments -o jsonpath="{.spec.ingress[0].from[0].namespaceSelector.matchLabels.kubernetes\.io/metadata\.name}")" && POD="$(kubectl get netpol allow-postgres-from-api -n payments -o jsonpath="{.spec.ingress[0].from[0].podSelector.matchLabels.app}")" && PORT="$(kubectl get netpol allow-postgres-from-api -n payments -o jsonpath="{.spec.ingress[0].ports[0].port}")" && [[ "${COUNT}" -eq 1 && "${NS}" == "payments" && "${POD}" == "api" && "${PORT}" == "5432" ]]'

check "Egress policy 'allow-api-to-postgres' targets app=postgres in payments on TCP 5432" \
  bash -c '[[ "$(kubectl get netpol allow-api-to-postgres -n payments -o jsonpath="{.spec.egress[0].to[0].namespaceSelector.matchLabels.kubernetes\.io/metadata\.name}:{.spec.egress[0].to[0].podSelector.matchLabels.app}:{.spec.egress[0].ports[0].port}")" == "payments:postgres:5432" ]]'

check "Egress policy 'allow-api-https-egress' excludes RFC1918 CIDRs and EC2 IMDS (169.254.169.254/32)" \
  bash -c 'EXCEPT="$(kubectl get netpol allow-api-https-egress -n payments -o jsonpath="{.spec.egress[0].to[0].ipBlock.except[*]}")" && [[ "${EXCEPT}" == *"10.0.0.0/8"* && "${EXCEPT}" == *"172.16.0.0/12"* && "${EXCEPT}" == *"192.168.0.0/16"* && "${EXCEPT}" == *"169.254.169.254/32"* ]]'

check "Pod 'payments/api' resolves DNS and connects to postgres:5432" \
  bash -c 'kubectl exec -n payments api -- nc -w 3 postgres.payments.svc.cluster.local 5432 | grep -q postgres-ok'

check "Pod 'debug/net-probe' is blocked from postgres:5432" \
  bash -c '! kubectl exec -n debug net-probe -- nc -w 2 postgres.payments.svc.cluster.local 5432 >/dev/null 2>&1'

echo "=== Summary: ${PASS} passed, ${FAIL} failed ==="
[[ "${FAIL}" -eq 0 ]]
