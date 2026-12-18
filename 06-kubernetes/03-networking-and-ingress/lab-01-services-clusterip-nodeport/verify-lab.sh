#!/usr/bin/env bash

# ==============================================================================
# Lab 01 Verification Script: Services (ClusterIP, NodePort, and DNS Discovery)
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
echo " 🔍 Verifying Lab 01: Services (ClusterIP, NodePort & DNS)"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify ClusterIP Service & Endpoints (Part 1)
echo -e "\n--- Part 1: ClusterIP Service & Endpoints ---"

if [[ -f "backend-clusterip.yaml" ]] || [[ -f "$HOME/k8s-labs/03-networking-and-ingress/lab-01/backend-clusterip.yaml" ]]; then
    pass "Bootstrapped manifest 'backend-clusterip.yaml' exists."
else
    fail "Manifest 'backend-clusterip.yaml' not found in current directory or ~/k8s-labs/03-networking-and-ingress/lab-01/."
fi

BACKEND_TYPE=$(kubectl get svc backend-svc -o jsonpath='{.spec.type}' 2>/dev/null)
BACKEND_EP=$(kubectl get endpoints backend-svc -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w)

if [[ "$BACKEND_TYPE" == "ClusterIP" && "$BACKEND_EP" -eq 3 ]]; then
    pass "Service 'backend-svc' (ClusterIP) is active with 3 healthy Pod endpoints."
else
    fail "Service 'backend-svc' check failed (Type: ${BACKEND_TYPE:-NotFound}, Endpoints: ${BACKEND_EP:-0}/3)."
fi

# 2. Verify NodePort Service (Part 2)
echo -e "\n--- Part 2: NodePort External Exposure ---"

NP_TYPE=$(kubectl get svc public-web-np -o jsonpath='{.spec.type}' 2>/dev/null)
NP_PORT=$(kubectl get svc public-web-np -o jsonpath='{.spec.ports[0].nodePort}' 2>/dev/null)
NP_EP=$(kubectl get endpoints public-web-np -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w)

if [[ "$NP_TYPE" == "NodePort" && "$NP_PORT" == "30080" && "$NP_EP" -eq 2 ]]; then
    pass "Service 'public-web-np' (NodePort ${NP_PORT}) is active with 2 healthy Pod endpoints."
else
    fail "Service 'public-web-np' check failed (Type: ${NP_TYPE:-NotFound}, NodePort: ${NP_PORT:-N/A}, Endpoints: ${NP_EP:-0}/2)."
fi

# 3. Verify Broken Services Fixes (Part 3)
echo -e "\n--- Part 3: Service Selector & TargetPort Troubleshooting ---"

# Task A: catalog-broken-selector
SEL_EP=$(kubectl get endpoints catalog-broken-selector -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w)
if [[ "$SEL_EP" -eq 2 ]]; then
    pass "Task A: 'catalog-broken-selector' selector fixed and populated with 2 Pod endpoints."
else
    fail "Task A: 'catalog-broken-selector' still has ${SEL_EP:-0} endpoints (expected 2)."
fi

# Task B: catalog-broken-port
PORT_TARGET=$(kubectl get svc catalog-broken-port -o jsonpath='{.spec.ports[0].targetPort}' 2>/dev/null)
PORT_EP=$(kubectl get endpoints catalog-broken-port -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w)

if [[ "$PORT_TARGET" == "80" && "$PORT_EP" -eq 2 ]]; then
    pass "Task B: 'catalog-broken-port' targetPort corrected to 80 with 2 Pod endpoints."
else
    fail "Task B: 'catalog-broken-port' check failed (targetPort: ${PORT_TARGET:-N/A}, Endpoints: ${PORT_EP:-0}/2)."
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
