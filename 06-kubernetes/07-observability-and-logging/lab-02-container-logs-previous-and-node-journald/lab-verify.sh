#!/usr/bin/env bash
set -euo pipefail

NS="logs-lab"
DEPLOY="crash-logger"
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

APP_ENV="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="APP_ENV")].value}')"
if [[ "$APP_ENV" == "prod" ]]; then
  pass "APP_ENV is set to prod"
else
  fail "APP_ENV is '${APP_ENV}', expected 'prod'"
fi

LOG_TARGET="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="LOG_TARGET")].value}')"
if [[ "$LOG_TARGET" == "stdout" ]]; then
  pass "LOG_TARGET is set to stdout"
else
  fail "LOG_TARGET is '${LOG_TARGET}', expected 'stdout'"
fi

POD_NAME="$(kubectl get pods -n "$NS" -l app="$DEPLOY" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')"
POD_READY="$(kubectl get pod "$POD_NAME" -n "$NS" -o jsonpath='{.status.containerStatuses[0].ready}')"
RESTARTS="$(kubectl get pod "$POD_NAME" -n "$NS" -o jsonpath='{.status.containerStatuses[0].restartCount}')"

if [[ "$POD_READY" == "true" && "${RESTARTS:-0}" -eq 0 ]]; then
  pass "Pod $POD_NAME is Ready with 0 restarts"
else
  fail "Pod $POD_NAME unhealthy (ready=${POD_READY}, restarts=${RESTARTS:-0})"
fi

if kubectl logs "$POD_NAME" -n "$NS" --tail=20 2>/dev/null | grep -q "status=healthy env=prod"; then
  pass "Pod $POD_NAME emits healthy structured logs to stdout"
else
  fail "Expected 'status=healthy env=prod' in kubectl logs for $POD_NAME"
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Verification failed with ${FAILURES} issue(s)." >&2
  exit 1
fi

echo "All challenge checks passed for $DEPLOY."
