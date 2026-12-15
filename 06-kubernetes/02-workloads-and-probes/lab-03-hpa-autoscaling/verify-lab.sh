#!/usr/bin/env bash

# ==============================================================================
# Lab 03 Verification Script: Horizontal Pod Autoscaling (HPA) & Metrics Server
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
echo " 🔍 Verifying Lab 03: Horizontal Pod Autoscaling (HPA)"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Metrics Server (Part 1)
echo -e "\n--- Part 1: Metrics Server Availability ---"

if kubectl top nodes &> /dev/null; then
    pass "Metrics Server is healthy and 'kubectl top nodes' returned metrics."
else
    fail "Metrics Server is unavailable ('kubectl top nodes' failed)."
fi

# 2. Verify php-apache Deployment, Service, HPA & Load Generator Cleanup (Part 2 & 3)
echo -e "\n--- Part 2 & 3: php-apache HPA & Scale-Out ---"

if [[ -f "php-apache-hpa.yaml" ]] || [[ -f "$HOME/k8s-labs/02-workloads-and-probes/lab-03/php-apache-hpa.yaml" ]]; then
    pass "Bootstrapped manifest 'php-apache-hpa.yaml' exists."
else
    fail "Manifest 'php-apache-hpa.yaml' not found in current directory or ~/k8s-labs/02-workloads-and-probes/lab-03/."
fi

HPA_MAX=$(kubectl get hpa php-apache -o jsonpath='{.spec.maxReplicas}' 2>/dev/null)
HPA_CURRENT=$(kubectl get hpa php-apache -o jsonpath='{.status.currentReplicas}' 2>/dev/null)
HPA_UTIL=$(kubectl get hpa php-apache -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null)

if [[ "$HPA_MAX" == "5" && -n "$HPA_UTIL" ]]; then
    pass "HPA 'php-apache' is active (maxReplicas=5, current CPU utilization=${HPA_UTIL}%, currentReplicas=${HPA_CURRENT})."
else
    fail "HPA 'php-apache' is missing or unable to read CPU metrics (maxReplicas: ${HPA_MAX:-NotFound}, CPU%: ${HPA_UTIL:-unknown})."
fi

if [[ "${HPA_CURRENT:-0}" -ge 2 ]]; then
    pass "HPA 'php-apache' successfully scaled out under load (currentReplicas=${HPA_CURRENT})."
else
    fail "HPA 'php-apache' has only ${HPA_CURRENT:-1} replica(s). Run the load-generator until replicas scale >= 2."
fi

if ! kubectl get pod load-generator &> /dev/null; then
    pass "Temporary pod 'load-generator' was properly deleted after testing."
else
    fail "Pod 'load-generator' is still running. Delete it with 'kubectl delete pod load-generator'."
fi

# 3. Verify Broken HPA Fix (Part 4)
echo -e "\n--- Part 4: Troubleshooting Missing CPU Requests ---"

LEGACY_CPU_REQ=$(kubectl get deployment legacy-worker -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}' 2>/dev/null)
LEGACY_UTIL=$(kubectl get hpa legacy-worker-hpa -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}' 2>/dev/null)

if [[ -n "$LEGACY_CPU_REQ" && -n "$LEGACY_UTIL" ]]; then
    pass "Deployment 'legacy-worker' defines CPU request (${LEGACY_CPU_REQ}) and 'legacy-worker-hpa' reports ${LEGACY_UTIL}% CPU."
else
    fail "HPA 'legacy-worker-hpa' still cannot read CPU metrics (CPU request: ${LEGACY_CPU_REQ:-unset}, metric: ${LEGACY_UTIL:-unknown})."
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
