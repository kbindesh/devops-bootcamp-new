#!/usr/bin/env bash

# ==============================================================================
# Lab 01 Verification Script: Deployments, ReplicaSets & Rolling Updates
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
echo " 🔍 Verifying Lab 01: Deployments, ReplicaSets & Rolling Updates"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Bootstrapped Manifest & Deployment State (Part 1 & Part 3 Rollback)
echo -e "\n--- Part 1 & 3: web-app Deployment, Scaling & Rollback ---"

if [[ -f "web-deployment.yaml" ]] || [[ -f "$HOME/k8s-labs/02-workloads-and-probes/lab-01/web-deployment.yaml" ]]; then
    pass "Bootstrapped manifest 'web-deployment.yaml' exists."
else
    fail "Manifest 'web-deployment.yaml' not found in current directory or ~/k8s-labs/02-workloads-and-probes/lab-01/."
fi

WEB_READY=$(kubectl get deployment web-app -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
WEB_IMAGE=$(kubectl get deployment web-app -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null)

if [[ "$WEB_READY" == "3" && "$WEB_IMAGE" == "nginx:1.25-alpine" ]]; then
    pass "Deployment 'web-app' has 3/3 Ready replicas running healthy image 'nginx:1.25-alpine'."
else
    fail "Deployment 'web-app' check failed (Ready replicas: ${WEB_READY:-0}/3, Image: ${WEB_IMAGE:-NotFound})."
fi

# Verify no broken Pods remain from the stalled rollout
BROKEN_PODS=$(kubectl get pods -l app=web-app --no-headers 2>/dev/null | grep -E "ImagePullBackOff|ErrImagePull" | wc -l)
if [[ "$BROKEN_PODS" -eq 0 ]]; then
    pass "Zero failing/broken Pods remain under 'web-app' after rollback."
else
    fail "Found ${BROKEN_PODS} failing Pod(s) under 'web-app'. Ensure 'kubectl rollout undo' completed."
fi

# Verify rollout history has multiple revisions (proving update + rollback occurred)
REV_COUNT=$(kubectl rollout history deployment/web-app 2>/dev/null | grep -E "^[0-9]+" | wc -l)
if [[ "$REV_COUNT" -ge 2 ]]; then
    pass "Deployment 'web-app' has ${REV_COUNT} rollout revisions recorded."
else
    fail "Deployment 'web-app' has fewer than 2 rollout revisions (found: ${REV_COUNT})."
fi

# 2. Verify Custom Strategy Deployment (Part 2.2)
echo -e "\n--- Part 2: Custom RollingUpdate Strategy (api-gateway) ---"

API_READY=$(kubectl get deployment api-gateway -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
API_SURGE=$(kubectl get deployment api-gateway -o jsonpath='{.spec.strategy.rollingUpdate.maxSurge}' 2>/dev/null)
API_UNAVAIL=$(kubectl get deployment api-gateway -o jsonpath='{.spec.strategy.rollingUpdate.maxUnavailable}' 2>/dev/null)

if [[ "$API_READY" == "4" && "$API_SURGE" == "1" && "$API_UNAVAIL" == "0" ]]; then
    pass "Deployment 'api-gateway' has 4/4 Ready replicas with maxSurge=1 and maxUnavailable=0."
else
    fail "Deployment 'api-gateway' check failed (Ready: ${API_READY:-0}/4, maxSurge: ${API_SURGE:-unset}, maxUnavailable: ${API_UNAVAIL:-unset})."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! All checks passed. You may now proceed to Part 5 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
