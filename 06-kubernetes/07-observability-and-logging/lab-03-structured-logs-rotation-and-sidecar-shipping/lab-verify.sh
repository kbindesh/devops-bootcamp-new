#!/usr/bin/env bash
set -euo pipefail

NS="ship-lab"
DEPLOY="shipper-app"
FAILURES=0

pass() {
  echo "[PASS] $1"
}

fail() {
  echo "[FAIL] $1" >&2
  FAILURES=$((FAILURES + 1))
}

if ! kubectl get deployment "$DEPLOY" -n "$NS" >/dev/null 2>&1; then
  fail "Deployment $DEPLOY not found in namespace $NS"
  exit 1
fi

READY_REPLICAS="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.status.readyReplicas}')"
DESIRED_REPLICAS="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.replicas}')"
if [[ "${READY_REPLICAS:-0}" -ge 1 && "${READY_REPLICAS:-0}" == "${DESIRED_REPLICAS:-1}" ]]; then
  pass "Deployment $DEPLOY has ${READY_REPLICAS}/${DESIRED_REPLICAS} ready replicas"
else
  fail "Deployment $DEPLOY ready replicas (${READY_REPLICAS:-0}) do not match desired (${DESIRED_REPLICAS:-1})"
fi

SIZE_LIMIT="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.volumes[?(@.name=="log-buffer")].emptyDir.sizeLimit}')"
if [[ -n "$SIZE_LIMIT" ]]; then
  pass "emptyDir volume log-buffer sets sizeLimit=${SIZE_LIMIT}"
else
  fail "emptyDir volume log-buffer is missing sizeLimit"
fi

SHIPPER_MOUNT="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[?(@.name=="shipper")].volumeMounts[?(@.name=="log-buffer")].mountPath}')"
if [[ "$SHIPPER_MOUNT" == "/var/log/service" ]]; then
  pass "shipper mounts log-buffer at /var/log/service"
else
  fail "shipper mountPath is '${SHIPPER_MOUNT}', expected '/var/log/service'"
fi

POD_NAME="$(kubectl get pods -n "$NS" -l app="$DEPLOY" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')"
SAMPLE_LINE="$(kubectl logs "$POD_NAME" -n "$NS" -c shipper --tail=20 2>/dev/null | grep '"status":"shipped"' | tail -n 1 || true)"

if [[ -n "$SAMPLE_LINE" ]] && printf '%s\n' "$SAMPLE_LINE" | python3 -c 'import sys, json; d = json.loads(sys.stdin.read()); assert d["service"] == "shipper-app" and d["status"] == "shipped"' 2>/dev/null; then
  pass "shipper streams valid JSON events from /var/log/service/events.log"
else
  fail "shipper did not emit valid JSON with service=shipper-app and status=shipped"
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Verification failed with ${FAILURES} issue(s)." >&2
  exit 1
fi

echo "All challenge checks passed for $DEPLOY."
