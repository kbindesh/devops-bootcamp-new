#!/usr/bin/env bash
set -euo pipefail

NS="obs-lab"
DEPLOY="pressure-app"
FAILURES=0

pass() {
  echo "[PASS] $1"
}

fail() {
  echo "[FAIL] $1" >&2
  FAILURES=$((FAILURES + 1))
}

to_mib() {
  local val="$1"
  if [[ "$val" =~ ^([0-9]+)Gi$ ]]; then
    echo $(( BASH_REMATCH[1] * 1024 ))
  elif [[ "$val" =~ ^([0-9]+)Mi$ ]]; then
    echo "${BASH_REMATCH[1]}"
  elif [[ "$val" =~ ^([0-9]+)Ki$ ]]; then
    echo $(( BASH_REMATCH[1] / 1024 ))
  else
    echo 0
  fi
}

to_millicores() {
  local val="$1"
  if [[ "$val" =~ ^([0-9]+)m$ ]]; then
    echo "${BASH_REMATCH[1]}"
  elif [[ "$val" =~ ^([0-9]+)$ ]]; then
    echo $(( BASH_REMATCH[1] * 1000 ))
  else
    echo 0
  fi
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

READINESS_PATH="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path}')"
if [[ "$READINESS_PATH" == "/ready" ]]; then
  pass "readinessProbe targets /ready"
else
  fail "readinessProbe path is '${READINESS_PATH}', expected '/ready'"
fi

LIVENESS_PATH="$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.httpGet.path}')"
if [[ "$LIVENESS_PATH" == "/live" ]]; then
  pass "livenessProbe targets /live"
else
  fail "livenessProbe path is '${LIVENESS_PATH}', expected '/live'"
fi

MEM_REQ="$(to_mib "$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')")"
MEM_LIM="$(to_mib "$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')")"
CPU_REQ="$(to_millicores "$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')")"
CPU_LIM="$(to_millicores "$(kubectl get deployment "$DEPLOY" -n "$NS" -o jsonpath='{.spec.template.spec.containers[0].resources.limits.cpu}')")"

if [[ "$MEM_REQ" -ge 96 && "$MEM_LIM" -ge 192 ]]; then
  pass "Memory requests/limits sufficient (${MEM_REQ}Mi / ${MEM_LIM}Mi)"
else
  fail "Memory requests/limits too low (${MEM_REQ}Mi / ${MEM_LIM}Mi; need >= 96Mi / 192Mi)"
fi

if [[ "$CPU_REQ" -ge 50 && "$CPU_LIM" -ge 250 ]]; then
  pass "CPU requests/limits sufficient (${CPU_REQ}m / ${CPU_LIM}m)"
else
  fail "CPU requests/limits too low (${CPU_REQ}m / ${CPU_LIM}m; need >= 50m / 250m)"
fi

POD_NAME="$(kubectl get pods -n "$NS" -l app="$DEPLOY" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')"
POD_READY="$(kubectl get pod "$POD_NAME" -n "$NS" -o jsonpath='{.status.containerStatuses[0].ready}')"
RESTARTS="$(kubectl get pod "$POD_NAME" -n "$NS" -o jsonpath='{.status.containerStatuses[0].restartCount}')"
LAST_REASON="$(kubectl get pod "$POD_NAME" -n "$NS" -o jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}')"

if [[ "$POD_READY" == "true" && "${RESTARTS:-0}" -eq 0 && "${LAST_REASON:-}" != "OOMKilled" ]]; then
  pass "Pod $POD_NAME is Ready with 0 restarts and no OOMKilled termination"
else
  fail "Pod $POD_NAME unhealthy (ready=${POD_READY}, restarts=${RESTARTS:-0}, lastReason=${LAST_REASON:-none})"
fi

if kubectl top pod "$POD_NAME" -n "$NS" --no-headers >/dev/null 2>&1; then
  pass "K3s metrics-server reports live metrics for $POD_NAME"
else
  fail "metrics-server did not return metrics for $POD_NAME"
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Verification failed with ${FAILURES} issue(s)." >&2
  exit 1
fi

echo "All challenge checks passed for $DEPLOY."
