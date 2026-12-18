#!/usr/bin/env bash

# ==============================================================================
# Lab 04 Verification Script: DaemonSets, Jobs, and CronJobs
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
echo " 🔍 Verifying Lab 04: DaemonSets, Jobs, and CronJobs"
echo "=================================================================="

# Check cluster connectivity
if ! kubectl cluster-info &> /dev/null; then
    echo -e "${RED}[ERROR]${NC} Cannot connect to Kubernetes cluster. Check your kubeconfig."
    exit 1
fi

# 1. Verify DaemonSet (Part 1)
echo -e "\n--- Part 1: Node-Level DaemonSet ---"

DS_DESIRED=$(kubectl get daemonset log-collector -o jsonpath='{.status.desiredNumberScheduled}' 2>/dev/null)
DS_READY=$(kubectl get daemonset log-collector -o jsonpath='{.status.numberReady}' 2>/dev/null)

if [[ -n "$DS_DESIRED" && "$DS_DESIRED" == "$DS_READY" && "$DS_READY" -ge 1 ]]; then
    pass "DaemonSet 'log-collector' has ${DS_READY}/${DS_DESIRED} Pods Ready across cluster nodes."
else
    fail "DaemonSet 'log-collector' is missing or not fully Ready (${DS_READY:-0}/${DS_DESIRED:-0})."
fi

# 2. Verify Single & Parallel Batch Jobs (Part 2)
echo -e "\n--- Part 2: Finite & Parallel Batch Jobs ---"

if [[ -f "pi-job.yaml" ]] || [[ -f "$HOME/k8s-labs/02-workloads-and-probes/lab-04/pi-job.yaml" ]]; then
    pass "Bootstrapped manifest 'pi-job.yaml' exists."
else
    fail "Manifest 'pi-job.yaml' not found in current directory or ~/k8s-labs/02-workloads-and-probes/lab-04/."
fi

PI_SUCCEEDED=$(kubectl get job pi-calculator -o jsonpath='{.status.succeeded}' 2>/dev/null)
if [[ "$PI_SUCCEEDED" == "1" ]]; then
    pass "Job 'pi-calculator' completed successfully (1/1)."
else
    fail "Job 'pi-calculator' has not completed (succeeded: ${PI_SUCCEEDED:-0}/1)."
fi

BATCH_SUCCEEDED=$(kubectl get job batch-processor -o jsonpath='{.status.succeeded}' 2>/dev/null)
if [[ "$BATCH_SUCCEEDED" == "6" ]]; then
    pass "Parallel Job 'batch-processor' completed all 6/6 work items."
else
    fail "Parallel Job 'batch-processor' has not finished all completions (succeeded: ${BATCH_SUCCEEDED:-0}/6)."
fi

# 3. Verify CronJob & Manual Job Trigger (Part 3)
echo -e "\n--- Part 3: CronJob & Manual Trigger ---"

CRON_SCHED=$(kubectl get cronjob db-backup -o jsonpath='{.spec.schedule}' 2>/dev/null)
if [[ "$CRON_SCHED" == "*/1 * * * *" ]]; then
    pass "CronJob 'db-backup' exists with schedule '*/1 * * * *'."
else
    fail "CronJob 'db-backup' is missing or has unexpected schedule ('${CRON_SCHED:-NotFound}')."
fi

MANUAL_SUCCEEDED=$(kubectl get job db-backup-manual -o jsonpath='{.status.succeeded}' 2>/dev/null)
if [[ "$MANUAL_SUCCEEDED" == "1" ]]; then
    pass "Manually triggered Job 'db-backup-manual' succeeded (1/1)."
else
    fail "Manual Job 'db-backup-manual' is missing or not completed (succeeded: ${MANUAL_SUCCEEDED:-0}/1)."
fi

# 4. Verify Broken Job Fix (Part 4)
echo -e "\n--- Part 4: Troubleshooting Broken Migration Job ---"

MIG_SUCCEEDED=$(kubectl get job broken-migration -o jsonpath='{.status.succeeded}' 2>/dev/null)
if [[ "$MIG_SUCCEEDED" == "1" ]]; then
    pass "Job 'broken-migration' fixed, re-created, and succeeded (1/1)."
else
    fail "Job 'broken-migration' has not succeeded (succeeded: ${MIG_SUCCEEDED:-0}/1)."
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
