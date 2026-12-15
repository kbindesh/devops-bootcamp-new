#!/usr/bin/env bash

# ==============================================================================
# Lab 03 Verification Script: Namespaces, ResourceQuotas, and LimitRanges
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
echo " 🔍 Verifying Lab 03: Namespaces, ResourceQuotas & LimitRanges"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Namespaces & Context
echo -e "\n--- Part 1: Namespaces & Active Context ---"

if kubectl get namespace team-alpha &> /dev/null; then
    pass "Namespace 'team-alpha' exists."
else
    fail "Namespace 'team-alpha' not found."
fi

BETA_LABEL=$(kubectl get namespace team-beta -o jsonpath='{.metadata.labels.env}' 2>/dev/null)
if [[ "$BETA_LABEL" == "staging" ]]; then
    pass "Namespace 'team-beta' exists with label 'env=staging'."
else
    fail "Namespace 'team-beta' is missing or lacks label 'env=staging'."
fi

CURRENT_NS=$(kubectl config view --minify --output 'jsonpath={..namespace}' 2>/dev/null)
if [[ "$CURRENT_NS" == "team-alpha" ]]; then
    pass "Current kubeconfig context namespace is set to 'team-alpha'."
else
    fail "Current kubeconfig context namespace is '${CURRENT_NS:-default}' (expected 'team-alpha')."
fi

# 2. Verify ResourceQuota & Compliant Pod
echo -e "\n--- Part 2: ResourceQuota Enforcement ---"

QUOTA_PODS=$(kubectl get resourcequota alpha-compute-quota -n team-alpha -o jsonpath='{.spec.hard.pods}' 2>/dev/null)
if [[ -n "$QUOTA_PODS" ]]; then
    pass "ResourceQuota 'alpha-compute-quota' is active in 'team-alpha' (hard.pods=${QUOTA_PODS})."
else
    fail "ResourceQuota 'alpha-compute-quota' not found in 'team-alpha'."
fi

ALPHA_WEB_PHASE=$(kubectl get pod alpha-web -n team-alpha -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$ALPHA_WEB_PHASE" == "Running" ]]; then
    pass "Compliant pod 'alpha-web' is Running in 'team-alpha'."
else
    fail "Pod 'alpha-web' is not Running in 'team-alpha' (status: ${ALPHA_WEB_PHASE:-NotFound})."
fi

# 3. Verify LimitRange & Auto-Sized Pod
echo -e "\n--- Part 3: LimitRange Default Injection ---"

if kubectl get limitrange alpha-default-limits -n team-alpha &> /dev/null; then
    pass "LimitRange 'alpha-default-limits' is active in 'team-alpha'."
else
    fail "LimitRange 'alpha-default-limits' not found in 'team-alpha'."
fi

AUTO_PHASE=$(kubectl get pod auto-sized-pod -n team-alpha -o jsonpath='{.status.phase}' 2>/dev/null)
AUTO_CPU_REQ=$(kubectl get pod auto-sized-pod -n team-alpha -o jsonpath='{.spec.containers[0].resources.requests.cpu}' 2>/dev/null)
if [[ "$AUTO_PHASE" == "Running" && "$AUTO_CPU_REQ" == "100m" ]]; then
    pass "Pod 'auto-sized-pod' is Running with LimitRange-injected CPU request (100m)."
else
    fail "Pod 'auto-sized-pod' is not Running or missing injected resource defaults (status: ${AUTO_PHASE:-NotFound})."
fi

# 4. Verify Troubleshooting Fixes (Part 4)
echo -e "\n--- Part 4: Quota & LimitRange Troubleshooting ---"

GREEDY_PHASE=$(kubectl get pod greedy-container -n team-alpha -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$GREEDY_PHASE" == "Running" ]]; then
    pass "Task A: 'greedy-container' limits adjusted and Pod is Running."
else
    fail "Task A: 'greedy-container' is not Running (status: ${GREEDY_PHASE:-NotFound})."
fi

FOURTH_PHASE=$(kubectl get pod fourth-pod -n team-alpha -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$FOURTH_PHASE" == "Running" ]]; then
    pass "Task B: 'alpha-compute-quota' pod limit raised and 'fourth-pod' is Running."
else
    fail "Task B: 'fourth-pod' is not Running (status: ${FOURTH_PHASE:-NotFound})."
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
