#!/usr/bin/env bash

# ==============================================================================
# Lab 04 Verification Script: Labels, Selectors & Annotations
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
echo " 🔍 Verifying Lab 04: Labels, Selectors & Annotations"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Imperative Label Modifications (Part 1)
echo -e "\n--- Part 1: Imperative Label Management ---"

FP_PHASE=$(kubectl get pod frontend-prod -o jsonpath='{.status.phase}' 2>/dev/null)
FP_RELEASE=$(kubectl get pod frontend-prod -o jsonpath='{.metadata.labels.release}' 2>/dev/null)
if [[ "$FP_PHASE" == "Running" && -z "$FP_RELEASE" ]]; then
    pass "Pod 'frontend-prod' is Running and temporary 'release' label was removed."
else
    fail "Pod 'frontend-prod' is missing, not Running, or still has 'release' label attached."
fi

FD_PHASE=$(kubectl get pod frontend-dev -o jsonpath='{.status.phase}' 2>/dev/null)
FD_ENV=$(kubectl get pod frontend-dev -o jsonpath='{.metadata.labels.env}' 2>/dev/null)
if [[ "$FD_PHASE" == "Running" && "$FD_ENV" == "staging" ]]; then
    pass "Pod 'frontend-dev' is Running with overwritten label 'env=staging'."
else
    fail "Pod 'frontend-dev' is missing, not Running, or 'env' label is '${FD_ENV:-NotFound}' (expected 'staging')."
fi

BP_PHASE=$(kubectl get pod backend-prod -o jsonpath='{.status.phase}' 2>/dev/null)
BP_TIER=$(kubectl get pod backend-prod -o jsonpath='{.metadata.labels.tier}' 2>/dev/null)
if [[ "$BP_PHASE" == "Running" && "$BP_TIER" == "backend" ]]; then
    pass "Pod 'backend-prod' is Running with label 'tier=backend'."
else
    fail "Pod 'backend-prod' is missing, not Running, or missing 'tier=backend'."
fi

# 2. Verify Annotations (Part 3)
echo -e "\n--- Part 3: Declarative & Imperative Annotations ---"

API_PHASE=$(kubectl get pod payment-api -o jsonpath='{.status.phase}' 2>/dev/null)
API_COMMIT=$(kubectl get pod payment-api -o jsonpath='{.metadata.annotations.git-commit}' 2>/dev/null)
API_SLACK=$(kubectl get pod payment-api -o jsonpath='{.metadata.annotations.oncall-slack}' 2>/dev/null)

if [[ "$API_PHASE" == "Running" && "$API_COMMIT" == "a8f92c1" && "$API_SLACK" == "#alerts-payments" ]]; then
    pass "Pod 'payment-api' is Running with both declarative ('git-commit') and imperative ('oncall-slack') annotations."
else
    fail "Pod 'payment-api' is not Running or missing required annotations ('git-commit=a8f92c1', 'oncall-slack=#alerts-payments')."
fi

# 3. Verify Label Troubleshooting Fixes (Part 4)
echo -e "\n--- Part 4: Label & Selector Troubleshooting ---"

MATCHED_PODS=$(kubectl get pods -l app=auth-service,env=prod,tier=backend -o jsonpath='{.items[*].metadata.name}' 2>/dev/null)

if [[ "$MATCHED_PODS" == *"auth-service-01"* && "$MATCHED_PODS" == *"auth-service-02"* ]]; then
    pass "Both 'auth-service-01' and 'auth-service-02' match selector 'app=auth-service,env=prod,tier=backend'."
else
    fail "Selector 'app=auth-service,env=prod,tier=backend' returned: '${MATCHED_PODS:-None}' (expected both auth-service-01 and auth-service-02)."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! All checks passed. You may now proceed to Part 6 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
