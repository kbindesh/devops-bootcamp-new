#!/usr/bin/env bash
set -euo pipefail

NS="otel-lab"
DEPLOY="orders-edge"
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

OTLP_URL="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="OTLP_TRACES_URL")].value}')"
if [[ "$OTLP_URL" == "http://otel-collector:4318/v1/traces" ]]; then
  pass "OTLP_TRACES_URL targets http://otel-collector:4318/v1/traces"
else
  fail "OTLP_TRACES_URL is '${OTLP_URL}', expected 'http://otel-collector:4318/v1/traces'"
fi

PROPAGATE="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="PROPAGATE_TRACEPARENT")].value}')"
if [[ "$PROPAGATE" == "true" ]]; then
  pass "PROPAGATE_TRACEPARENT is enabled ('true')"
else
  fail "PROPAGATE_TRACEPARENT is '${PROPAGATE}', expected 'true'"
fi

POD_NAME="$(kubectl get pods -n "$NS" -l app="$DEPLOY" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')"
if kubectl logs "$POD_NAME" -n "$NS" --tail=20 2>/dev/null | grep -q "exported=true .* propagated=true"; then
  pass "Pod $POD_NAME exports OTLP/HTTP spans and propagates matching trace_id downstream"
else
  fail "Pod $POD_NAME logs do not yet confirm 'exported=true ... propagated=true'"
fi

if kubectl logs deployment/otel-collector -n "$NS" --tail=200 2>/dev/null | grep -q "orders-edge"; then
  pass "otel-collector ingested spans for service.name=orders-edge"
else
  fail "otel-collector logs do not contain spans from orders-edge yet"
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Verification failed with ${FAILURES} issue(s)." >&2
  exit 1
fi

echo "All challenge checks passed for $DEPLOY."
