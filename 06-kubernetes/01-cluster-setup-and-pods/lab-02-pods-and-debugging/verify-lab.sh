#!/usr/bin/env bash

# ==============================================================================
# Lab 02 Verification Script: Pods, Imperative Workflows, and Debugging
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

echo "============================================================"
echo " 🔍 Verifying Lab 02: Pods, Imperative Workflows & Debugging"
echo "============================================================"

# Check if kubectl is available and cluster is reachable
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Imperative Pod (quick-nginx)
echo -e "\n--- Part 1: Imperative & Declarative Pods ---"
QUICK_PHASE=$(kubectl get pod quick-nginx -o jsonpath='{.status.phase}' 2>/dev/null)
QUICK_LABEL=$(kubectl get pod quick-nginx -o jsonpath='{.metadata.labels.app}' 2>/dev/null)

if [[ "$QUICK_PHASE" == "Running" && "$QUICK_LABEL" == "quick" ]]; then
    pass "Imperative pod 'quick-nginx' is Running with label 'app=quick'."
else
    fail "Pod 'quick-nginx' is missing, not Running (status: ${QUICK_PHASE:-NotFound}), or missing label 'app=quick'."
fi

# 2. Verify Declarative Pod (web-pod) & Manifest File
if [[ -f "web-pod.yaml" ]] || [[ -f "$HOME/k8s-labs/lab-02/web-pod.yaml" ]]; then
    pass "Bootstrapped manifest 'web-pod.yaml' exists."
else
    fail "Manifest 'web-pod.yaml' not found in current directory or ~/k8s-labs/lab-02/."
fi

WEB_PHASE=$(kubectl get pod web-pod -o jsonpath='{.status.phase}' 2>/dev/null)
WEB_LABEL=$(kubectl get pod web-pod -o jsonpath='{.metadata.labels.app}' 2>/dev/null)

if [[ "$WEB_PHASE" == "Running" && "$WEB_LABEL" == "frontend" ]]; then
    pass "Declarative pod 'web-pod' is Running with label 'app=frontend'."
else
    fail "Pod 'web-pod' is missing, not Running (status: ${WEB_PHASE:-NotFound}), or missing label 'app=frontend'."
fi

# 3. Verify Ephemeral Pod Cleanup (tmp-debug)
echo -e "\n--- Part 2: Ephemeral Debug Pod ---"
if ! kubectl get pod tmp-debug &> /dev/null; then
    pass "Ephemeral pod 'tmp-debug' was properly cleaned up (--rm)."
else
    fail "Pod 'tmp-debug' still exists. Remember to use '--rm' or delete it after debugging."
fi

# 4. Verify Multi-Container Sidecar Pod (log-generator)
echo -e "\n--- Part 3: Multi-Container Sidecar Pod ---"
SIDECAR_READY=$(kubectl get pod log-generator -o jsonpath='{.status.containerStatuses[*].ready}' 2>/dev/null)
SIDECAR_LOGS=$(kubectl logs log-generator -c log-reader --tail=1 2>/dev/null)

if [[ "$SIDECAR_READY" == "true true" ]] && [[ "$SIDECAR_LOGS" == *"App heartbeat"* ]]; then
    pass "Multi-container pod 'log-generator' has 2/2 containers Ready and shared volume logs working."
else
    fail "Pod 'log-generator' is not 2/2 Ready or 'log-reader' is not receiving logs from 'app-writer'."
fi

# 5. Verify Troubleshooting Fixes (Part 4)
echo -e "\n--- Part 4: Troubleshooting Scenarios ---"

# Task A: broken-image
IMG_PHASE=$(kubectl get pod broken-image -o jsonpath='{.status.phase}' 2>/dev/null)
IMG_READY=$(kubectl get pod broken-image -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
if [[ "$IMG_PHASE" == "Running" && "$IMG_READY" == "true" ]]; then
    pass "Task A: 'broken-image' image tag fixed and Pod is Running."
else
    fail "Task A: 'broken-image' is still failing (status: ${IMG_PHASE:-NotFound})."
fi

# Task B: broken-command
CMD_PHASE=$(kubectl get pod broken-command -o jsonpath='{.status.phase}' 2>/dev/null)
CMD_READY=$(kubectl get pod broken-command -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
if [[ "$CMD_PHASE" == "Running" && "$CMD_READY" == "true" ]]; then
    pass "Task B: 'broken-command' command fixed and Pod is Running."
else
    fail "Task B: 'broken-command' is still failing (status: ${CMD_PHASE:-NotFound})."
fi

# Task C: broken-resources
RES_PHASE=$(kubectl get pod broken-resources -o jsonpath='{.status.phase}' 2>/dev/null)
RES_READY=$(kubectl get pod broken-resources -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
if [[ "$RES_PHASE" == "Running" && "$RES_READY" == "true" ]]; then
    pass "Task C: 'broken-resources' CPU/Memory requests fixed and Pod is Running."
else
    fail "Task C: 'broken-resources' is still Pending or failing (status: ${RES_PHASE:-NotFound})."
fi

# Summary
echo -e "\n============================================================"
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "============================================================"

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! All checks passed. You may now proceed to Part 5 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
