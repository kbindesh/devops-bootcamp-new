#!/usr/bin/env bash

# ==============================================================================
# Lab 02 Verification Script: Ingress Routing & Kubernetes Gateway API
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
echo " 🔍 Verifying Lab 02: Ingress Routing & Kubernetes Gateway API"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Standard Ingress Routing with Traefik (Part 1)
echo -e "\n--- Part 1: Standard Ingress Routing (Traefik) ---"

ING_CLASS=$(kubectl get ingress store-ingress -o jsonpath='{.spec.ingressClassName}' 2>/dev/null)
RESP_V1=$(curl -s -H "Host: shop.local" http://localhost/v1 2>/dev/null)
RESP_V2=$(curl -s -H "Host: shop.local" http://localhost/v2 2>/dev/null)

if [[ "$ING_CLASS" == "traefik" && "$RESP_V1" == *"Store API v1"* && "$RESP_V2" == *"Store API v2"* ]]; then
    pass "Ingress 'store-ingress' (traefik) routes /v1 and /v2 accurately."
else
    fail "Ingress 'store-ingress' check failed (Class: ${ING_CLASS:-NotFound}, /v1: '${RESP_V1:-Empty}', /v2: '${RESP_V2:-Empty}')."
fi

# 2. Verify Kubernetes Gateway API & Canary HTTPRoute (Part 2)
echo -e "\n--- Part 2: Kubernetes Gateway API (Gateway & HTTPRoute) ---"

GW_PROGRAMMED=$(kubectl get gateway store-gateway -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null)
if [[ "$GW_PROGRAMMED" == "True" ]]; then
    pass "Gateway 'store-gateway' is Programmed and active."
else
    fail "Gateway 'store-gateway' is missing or not Programmed (status: ${GW_PROGRAMMED:-NotFound})."
fi

CANARY_HEADER_RESP=$(curl -s -H "Host: gateway.shop.local" -H "X-Canary: true" http://localhost/ 2>/dev/null)
if [[ "$CANARY_HEADER_RESP" == *"Store API v2"* ]]; then
    pass "HTTPRoute 'store-canary-route' routes 'X-Canary: true' traffic to Store API v2."
else
    fail "HTTPRoute 'store-canary-route' header routing failed (Response: '${CANARY_HEADER_RESP:-Empty}')."
fi

# 3. Verify Broken Routing Fixes (Part 3)
echo -e "\n--- Part 3: Troubleshooting Ingress & HTTPRoute ---"

# Task A: broken-admin-ingress
ADMIN_RESP=$(curl -s -H "Host: admin.shop.local" http://localhost/ 2>/dev/null)
if [[ "$ADMIN_RESP" == *"Store API v1"* ]]; then
    pass "Task A: 'broken-admin-ingress' updated to 'traefik' and routes admin.shop.local to v1."
else
    fail "Task A: 'broken-admin-ingress' still failing (Response: '${ADMIN_RESP:-Empty}')."
fi

# Task B: broken-gateway-route
BROKEN_GW_RESP=$(curl -s -H "Host: broken.shop.local" http://localhost/ 2>/dev/null)
if [[ "$BROKEN_GW_RESP" == *"Store API v2"* ]]; then
    pass "Task B: 'broken-gateway-route' attached to 'store-gateway' and routes broken.shop.local to v2."
else
    fail "Task B: 'broken-gateway-route' still failing (Response: '${BROKEN_GW_RESP:-Empty}')."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! Section 03 is complete. You may now proceed to Part 5 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
