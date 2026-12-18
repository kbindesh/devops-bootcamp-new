#!/usr/bin/env bash

# ==============================================================================
# Lab 05 Verification Script: Pod Scheduling, Taints, Tolerations & Affinity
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
echo " 🔍 Verifying Lab 05: Scheduling, Taints, Tolerations & Affinity"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify Node Label & nodeSelector Pod (Part 1)
echo -e "\n--- Part 1: Node Labels & nodeSelector ---"

SSD_NODES=$(kubectl get nodes -l disktype=ssd -o jsonpath='{.items[*].metadata.name}' 2>/dev/null)
if [[ -n "$SSD_NODES" ]]; then
    pass "Found node(s) labeled with 'disktype=ssd': ${SSD_NODES}."
else
    fail "No cluster node has label 'disktype=ssd'."
fi

SSD_POD_PHASE=$(kubectl get pod cache-ssd-pod -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$SSD_POD_PHASE" == "Running" ]]; then
    pass "Pod 'cache-ssd-pod' scheduled via nodeSelector and is Running."
else
    fail "Pod 'cache-ssd-pod' is not Running (status: ${SSD_POD_PHASE:-NotFound})."
fi

# 2. Verify Toleration Pod & Taint Removal (Part 2)
echo -e "\n--- Part 2: Taints & Tolerations ---"

TOL_POD_PHASE=$(kubectl get pod payment-processor -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$TOL_POD_PHASE" == "Running" ]]; then
    pass "Pod 'payment-processor' with toleration is Running."
else
    fail "Pod 'payment-processor' is not Running (status: ${TOL_POD_PHASE:-NotFound})."
fi

# Check that temporary dedicated=payments taint was removed as instructed in Part 2.2
ACTIVE_TAINTS=$(kubectl get nodes -o jsonpath='{.items[*].spec.taints[?(@.key=="dedicated")].key}' 2>/dev/null)
if [[ -z "$ACTIVE_TAINTS" ]]; then
    pass "Temporary 'dedicated=payments:NoSchedule' taint was properly removed from nodes."
else
    fail "Temporary taint 'dedicated' is still present on a node. Remove it before finishing."
fi

# 3. Verify Node Affinity Deployment (Part 3)
echo -e "\n--- Part 3: Node Affinity Deployment ---"

AFF_READY=$(kubectl get deployment web-affinity -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
if [[ "$AFF_READY" == "2" ]]; then
    pass "Deployment 'web-affinity' has 2/2 Ready replicas scheduled via Node Affinity."
else
    fail "Deployment 'web-affinity' does not have 2/2 Ready replicas (Ready: ${AFF_READY:-0}/2)."
fi

# 4. Verify Broken Scheduling Fix (Part 4)
echo -e "\n--- Part 4: Troubleshooting Unschedulable Pod ---"

GPU_PHASE=$(kubectl get pod gpu-analytics-job -o jsonpath='{.status.phase}' 2>/dev/null)
if [[ "$GPU_PHASE" == "Running" ]]; then
    pass "Pod 'gpu-analytics-job' scheduling mismatch resolved and Pod is Running."
else
    fail "Pod 'gpu-analytics-job' is still Pending or missing (status: ${GPU_PHASE:-NotFound})."
fi

# Summary
echo -e "\n=================================================================="
echo -e " Summary: ${GREEN}${PASS_COUNT} Passed${NC} | ${RED}${FAIL_COUNT} Failed${NC}"
echo "=================================================================="

if [[ "$FAIL_COUNT" -eq 0 ]]; then
    echo -e "${GREEN}🎉 Congratulations! Section 02 is complete. You may now proceed to Part 6 (Cleanup).${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠️  Some checks failed. Review the output above, fix the issues, and re-run ./verify-lab.sh.${NC}"
    exit 1
fi
