#!/usr/bin/env bash
set -euo pipefail

NS="prom-lab"
FAILURES=0

pass() {
  echo "[PASS] $1"
}

fail() {
  echo "[FAIL] $1" >&2
  FAILURES=$((FAILURES + 1))
}

if ! kubectl get svc checkout-metrics -n "$NS" >/dev/null 2>&1; then
  fail "Service checkout-metrics not found in namespace $NS"
  exit 1
fi

SCRAPE_ANN="$(kubectl get svc checkout-metrics -n "$NS" -o jsonpath='{.metadata.annotations.prometheus\.io/scrape}')"
PORT_NAME="$(kubectl get svc checkout-metrics -n "$NS" -o jsonpath='{.spec.ports[0].name}')"
if [[ "$SCRAPE_ANN" == "true" && "$PORT_NAME" == "metrics" ]]; then
  pass "Service checkout-metrics enables scraping on named port 'metrics'"
else
  fail "Service checkout-metrics invalid (scrape='${SCRAPE_ANN}', portName='${PORT_NAME}')"
fi

SM_SEL="$(kubectl get servicemonitor checkout-metrics -n "$NS" -o jsonpath='{.spec.selector.matchLabels.app}')"
SM_PORT="$(kubectl get servicemonitor checkout-metrics -n "$NS" -o jsonpath='{.spec.endpoints[0].port}')"
if [[ "$SM_SEL" == "checkout-metrics" && "$SM_PORT" == "metrics" ]]; then
  pass "ServiceMonitor checkout-metrics matches app=checkout-metrics on port 'metrics'"
else
  fail "ServiceMonitor checkout-metrics invalid (matchLabels.app='${SM_SEL}', endpoint.port='${SM_PORT}')"
fi

RULE_EXPR="$(kubectl get prometheusrule checkout-alerts -n "$NS" -o jsonpath='{.spec.groups[0].rules[0].expr}')"
if [[ "$RULE_EXPR" == "checkout_error_ratio > 0.05" ]]; then
  pass "PrometheusRule checkout-alerts evaluates 'checkout_error_ratio > 0.05'"
else
  fail "PrometheusRule expression is '${RULE_EXPR}', expected 'checkout_error_ratio > 0.05'"
fi

TARGETS_JSON="$(kubectl get --raw "/api/v1/namespaces/${NS}/services/prometheus:9090/proxy/api/v1/targets" 2>/dev/null || echo '{}')"
if printf '%s' "$TARGETS_JSON" | python3 -c '
import sys, json
data = json.load(sys.stdin).get("data", {}).get("activeTargets", [])
assert any(t.get("labels", {}).get("service") == "checkout-metrics" and t.get("health") == "up" for t in data)
' 2>/dev/null; then
  pass "Prometheus actively scrapes checkout-metrics with health=up"
else
  fail "Prometheus target checkout-metrics is missing or not healthy"
fi

ALERTS_JSON="$(kubectl get --raw "/api/v1/namespaces/${NS}/services/prometheus:9090/proxy/api/v1/alerts" 2>/dev/null || echo '{}')"
if printf '%s' "$ALERTS_JSON" | python3 -c '
import sys, json
alerts = json.load(sys.stdin).get("data", {}).get("alerts", [])
assert any(a.get("labels", {}).get("alertname") == "CheckoutHighErrorRatio" and a.get("state") in ("pending", "firing") for a in alerts)
' 2>/dev/null; then
  pass "Prometheus evaluates CheckoutHighErrorRatio alert (pending/firing)"
else
  fail "CheckoutHighErrorRatio alert is not active in Prometheus yet"
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Verification failed with ${FAILURES} issue(s)." >&2
  exit 1
fi

echo "All challenge checks passed for checkout-metrics."
