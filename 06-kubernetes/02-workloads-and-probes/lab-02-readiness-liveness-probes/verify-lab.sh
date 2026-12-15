#!/usr/bin/env bash

# ==============================================================================
# Lab 02 Verification Script: Liveness, Readiness, and Startup Probes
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
echo " 🔍 Verifying Lab 02: Liveness, Readiness, and Startup Probes"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Liveness Probe Demo (Part 1)
echo -e "\n--- Part 1: Liveness Probe Container Restart ---"

LIVE_PHASE=$(kubectl get pod liveness-demo -o jsonpath='{.status.phase}' 2>/dev/null)
LIVE_RESTARTS=$(kubectl get pod liveness-demo -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null)

if [[ "$LIVE_PHASE" == "Running" && "${LIVE_RESTARTS:-0}" -ge 1 ]]; then
    pass "Pod 'liveness-demo' is Running and recorded ${LIVE_RESTARTS} Liveness-triggered restart(s)."
else
    fail "Pod 'liveness-demo' is not Running or has 0 restarts (status: ${LIVE_PHASE:-NotFound}, restarts: ${LIVE_RESTARTS:-0})."
fi

# 2. Verify Readiness Probe & Service Endpoints (Part 2)
echo -e "\n--- Part 2: Readiness Probe & Service Endpoints ---"

READY_REPLICAS=$(kubectl get deployment web-readiness -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
EP_COUNT=$(kubectl get endpoints web-readiness-svc -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w)

if [[ "$READY_REPLICAS" == "2" && "$EP_COUNT" -eq 2 ]]; then
    pass "Deployment 'web-readiness' has 2/2 Ready pods and 2 active Service endpoints."
else
    fail "Deployment 'web-readiness' check failed (Ready pods: ${READY_REPLICAS:-0}/2, Service endpoints: ${EP_COUNT:-0})."
fi

# 3. Verify Startup Probe Pod (Part 3)
echo -e "\n--- Part 3: Startup Probe Protection ---"

SLOW_READY=$(kubectl get pod slow-boot-app -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
SLOW_RESTARTS=$(kubectl get pod slow-boot-app -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null)

if [[ "$SLOW_READY" == "true" && "${SLOW_RESTARTS:-1}" -eq 0 ]]; then
    pass "Pod 'slow-boot-app' completed slow initialization cleanly (1/1 Ready, 0 restarts)."
else
    fail "Pod 'slow-boot-app' is not Ready or restarted prematurely (Ready: ${SLOW_READY:-false}, Restarts: ${SLOW_RESTARTS:-N/A})."
fi

# 4. Verify Probe Troubleshooting Fixes (Part 4)
echo -e "\n--- Part 4: Troubleshooting Misconfigured Probes ---"

# Task A: broken-liveness-port
PORT_READY=$(kubectl get pod broken-liveness-port -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
PORT_VAL=$(kubectl get pod broken-liveness-port -o jsonpath='{.spec.containers[0].livenessProbe.httpGet.port}' 2>/dev/null)

if [[ "$PORT_READY" == "true" && "$PORT_VAL" == "80" ]]; then
    pass "Task A: 'broken-liveness-port' fixed to port 80 and is 1/1 Ready."
else
    fail "Task A: 'broken-liveness-port' is not Ready or still targeting wrong port (Ready: ${PORT_READY:-false}, Port: ${PORT_VAL:-N/A})."
fi

# Task B: broken-startup-timeout
BOOT_READY=$(kubectl get pod broken-startup-timeout -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null)
BOOT_THRESH=$(kubectl get pod broken-startup-timeout -o jsonpath='{.spec.containers[0].startupProbe.failureThreshold}' 2>/dev/null)

if [[ "$BOOT_READY" == "true" && "${BOOT_THRESH:-0}" -ge 5 ]]; then
    pass "Task B: 'broken-startup-timeout' threshold increased (${BOOT_THRESH}) and Pod is 1/1 Ready."
else
    fail "Task B: 'broken-startup-timeout' is not Ready or failureThreshold is still too low (Ready: ${BOOT_READY:-false}, Threshold: ${BOOT_THRESH:-N/A})."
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
