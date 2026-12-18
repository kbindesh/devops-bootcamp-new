#!/usr/bin/env bash

# ==============================================================================
# Lab 01 Verification Script: ConfigMaps (Env Injection, Volumes & Immutability)
# Usage: chmod +x verify-lab.sh && ./verify-lab.sh
# ==============================================================================

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

PASS_COUNT=0
FAIL_COUNT=0

pass() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((PASS_COUNT++))
}

fail() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((FAIL_COUNT++))
}

echo "=================================================================="
echo " 🔍 Verifying Lab 01: ConfigMaps (Env, Volumes & Immutability)"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify ConfigMaps Creation (Part 1 & 3)
echo -e "\n--- Part 1 & 3: ConfigMap Objects & Immutability ---"

APP_ENV_VAL=$(kubectl get configmap app-env-config -o jsonpath='{.data.APP_ENV}' 2>/dev/null)
if [[ "$APP_ENV_VAL" == "production" ]]; then
    pass "ConfigMap 'app-env-config' exists with APP_ENV=production."
else
    fail "ConfigMap 'app-env-config' is missing or lacks APP_ENV=production."
fi

IMMUTABLE_FLAG=$(kubectl get configmap release-metadata -o jsonpath='{.immutable}' 2>/dev/null)
if [[ "$IMMUTABLE_FLAG" == "true" ]]; then
    pass "ConfigMap 'release-metadata' exists with immutable=true."
else
    fail "ConfigMap 'release-metadata' is missing or does not have immutable=true."
fi

# 2. Verify Environment Injection Pod (Part 2)
echo -e "\n--- Part 2: Environment Variable Injection ---"

ENV_POD_PHASE=$(kubectl get pod env-demo-pod -o jsonpath='{.status.phase}' 2>/dev/null)
ENV_LOGS=$(kubectl logs env-demo-pod 2>/dev/null)

if [[ "$ENV_POD_PHASE" == "Running" && "$ENV_LOGS" == *"CUSTOM_MODE=production"* && "$ENV_LOGS" == *"MAX_CONNECTIONS=250"* ]]; then
    pass "Pod 'env-demo-pod' is Running with ConfigMap keys injected via valueFrom and envFrom."
else
    fail "Pod 'env-demo-pod' is not Running or missing expected environment variables in logs."
fi

# 3. Verify Hot-Reloaded Volume Mount Deployment (Part 3)
echo -e "\n--- Part 3: ConfigMap Volume Mount & Hot-Reload ---"

VOL_POD=$(kubectl get pods -l app=web-config-demo -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
VOL_RESP=$(kubectl exec "$VOL_POD" -- wget -qO- http://localhost/ 2>/dev/null)

if [[ "$VOL_RESP" == *"Served via ConfigMap Volume Mount (v2)"* ]]; then
    pass "Deployment 'web-config-demo' hot-reloaded ConfigMap and serves '(v2)'."
else
    fail "Deployment 'web-config-demo' is not serving '(v2)' (Response: '${VOL_RESP:-Empty}')."
fi

# 4. Verify CreateContainerConfigError Troubleshooting Fix (Part 4)
echo -e "\n--- Part 4: Troubleshooting CreateContainerConfigError ---"

BROKEN_PHASE=$(kubectl get pod broken-config-pod -o jsonpath='{.status.phase}' 2>/dev/null)
BROKEN_READY=$(kubectl get pod broken-config-pod -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)

if [[ "$BROKEN_PHASE" == "Running" && "$BROKEN_READY" == "true" ]]; then
    pass "Pod 'broken-config-pod' resolved CreateContainerConfigError and is 1/1 Running."
else
    fail "Pod 'broken-config-pod' is still failing or not Running (status: ${BROKEN_PHASE:-NotFound})."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! Lab 01 is complete. You may now proceed to Part 6 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
