#!/usr/bin/env bash

# ==============================================================================
# Lab 02 Verification Script: Secrets, ImagePullSecrets, TLS & Security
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
echo " 🔍 Verifying Lab 02: Secrets, ImagePullSecrets, TLS & Security"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Opaque & Immutable Secrets (Part 1)
echo -e "\n--- Part 1: Opaque & Immutable Secrets ---"

DB_USER_DEC=$(kubectl get secret db-credentials -o jsonpath='{.data.DB_USER}' 2>/dev/null | base64 -d 2>/dev/null)
if [[ "$DB_USER_DEC" == "app_admin" ]]; then
    pass "Secret 'db-credentials' exists with valid DB_USER key."
else
    fail "Secret 'db-credentials' is missing or DB_USER does not decode to 'app_admin'."
fi

PAY_IMMUTABLE=$(kubectl get secret payment-gateway-secret -o jsonpath='{.immutable}' 2>/dev/null)
if [[ "$PAY_IMMUTABLE" == "true" ]]; then
    pass "Secret 'payment-gateway-secret' exists with immutable=true."
else
    fail "Secret 'payment-gateway-secret' is missing or does not have immutable=true."
fi

# 2. Verify Read-Only Volume Mount with 0400 Permissions (Part 2)
echo -e "\n--- Part 2: Secret Volume Mount & File Permissions ---"

SEC_PHASE=$(kubectl get pod secure-app-pod -o jsonpath='{.status.phase}' 2>/dev/null)
SEC_MODE=$(kubectl get pod secure-app-pod -o jsonpath='{.spec.volumes[0].secret.defaultMode}' 2>/dev/null)
SEC_CONTENT=$(kubectl exec secure-app-pod -- cat /etc/db-creds/DB_USER 2>/dev/null)

if [[ "$SEC_PHASE" == "Running" && "$SEC_MODE" == "256" && "$SEC_CONTENT" == "app_admin" ]]; then
    pass "Pod 'secure-app-pod' mounts 'db-credentials' read-only with mode 0400."
else
    fail "Pod 'secure-app-pod' check failed (Phase: ${SEC_PHASE:-NotFound}, defaultMode decimal: ${SEC_MODE:-unset})."
fi

# 3. Verify TLS & Docker Registry Secrets (Part 3)
echo -e "\n--- Part 3: TLS Secret & imagePullSecrets ---"

TLS_TYPE=$(kubectl get secret shop-tls-cert -o jsonpath='{.type}' 2>/dev/null)
if [[ "$TLS_TYPE" == "kubernetes.io/tls" ]]; then
    pass "TLS Secret 'shop-tls-cert' exists with type 'kubernetes.io/tls'."
else
    fail "TLS Secret 'shop-tls-cert' is missing or wrong type ('${TLS_TYPE:-NotFound}')."
fi

REG_TYPE=$(kubectl get secret regcred -o jsonpath='{.type}' 2>/dev/null)
PULL_SECRET=$(kubectl get pod registry-auth-pod -o jsonpath='{.spec.imagePullSecrets[0].name}' 2>/dev/null)
REG_PHASE=$(kubectl get pod registry-auth-pod -o jsonpath='{.status.phase}' 2>/dev/null)

if [[ "$REG_TYPE" == "kubernetes.io/dockerconfigjson" && "$PULL_SECRET" == "regcred" && "$REG_PHASE" == "Running" ]]; then
    pass "Docker registry Secret 'regcred' is attached to Running pod 'registry-auth-pod'."
else
    fail "Registry Secret or 'registry-auth-pod' check failed (Secret type: ${REG_TYPE:-NotFound}, Pod status: ${REG_PHASE:-NotFound})."
fi

# 4. Verify Secret Reference Troubleshooting Fix (Part 4)
echo -e "\n--- Part 4: Troubleshooting Missing Secret References ---"

BROKEN_PHASE=$(kubectl get pod broken-secret-pod -o jsonpath='{.status.phase}' 2>/dev/null)
BROKEN_READY=$(kubectl get pod broken-secret-pod -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)

if [[ "$BROKEN_PHASE" == "Running" && "$BROKEN_READY" == "true" ]]; then
    pass "Pod 'broken-secret-pod' resolved CreateContainerConfigError and is 1/1 Running."
else
    fail "Pod 'broken-secret-pod' is still failing or not Running (status: ${BROKEN_PHASE:-NotFound})."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! Section 04 is complete. You may now proceed to Part 6 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
