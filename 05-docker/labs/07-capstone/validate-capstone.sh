#!/usr/bin/env bash
set -euo pipefail

STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/broken-stack" && pwd)"
PASS=0
FAIL=0

pass() { echo "✅ PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "❌ FAIL: $1"; FAIL=$((FAIL + 1)); }

echo "========================================================"
echo " Capstone Automated Verification Suite"
echo "========================================================"

cd "$STACK_DIR"

# 1. Check all 3 services are running
RUNNING_COUNT=$(docker compose ps --status running -q | wc -l)
if [[ "$RUNNING_COUNT" -ge 3 ]]; then
  pass "All 3 Compose services (frontend, backend, db) are running"
else
  fail "Expected 3 running services, found ${RUNNING_COUNT}"
fi

# 2. Check Frontend HTTP 200 on EC2 port 8080
if curl -sf http://localhost:8080 >/dev/null 2>&1; then
  pass "Frontend is reachable on http://localhost:8080"
else
  fail "Frontend is not responding on http://localhost:8080"
fi

# 3. Check Backend Non-Root Execution
BACKEND_UID=$(docker compose exec -T backend id -u 2>/dev/null | tr -d '\r' || echo "0")
if [[ "$BACKEND_UID" != "0" && -n "$BACKEND_UID" ]]; then
  pass "Backend container is running as non-root user (UID: ${BACKEND_UID})"
else
  fail "Backend container is still running as root (UID 0)"
fi

# 4. Check Network Isolation (frontend must NOT reach db directly)
if docker compose exec -T frontend ping -c 1 -W 1 db >/dev/null 2>&1; then
  fail "Security breach: frontend container can directly ping db container"
else
  pass "Network segmentation enforced (frontend is isolated from db)"
fi

# 5. Check API -> DB Connectivity & Volume Persistence Across Restart
FIRST_RESP=$(curl -sf http://localhost:8080/api/records || echo "")
if echo "$FIRST_RESP" | grep -q '"status":"ok"'; then
  pass "End-to-end API -> Database query succeeded"
else
  fail "API endpoint /api/records failed (Response: ${FIRST_RESP})"
fi

echo "▶ Testing data persistence across 'docker compose down' and 'up -d'..."
docker compose down >/dev/null 2>&1
docker compose up -d >/dev/null 2>&1
sleep 5

SECOND_RESP=$(curl -sf http://localhost:8080/api/records || echo "")
RECORD_COUNT=$(echo "$SECOND_RESP" | grep -o '"persisted_records":[0-9]*' | cut -d: -f2 || echo "0")

if [[ "$RECORD_COUNT" -ge 2 ]]; then
  pass "Database persisted records across container recreation (count: ${RECORD_COUNT})"
else
  fail "Database lost records after 'docker compose down' (count: ${RECORD_COUNT})"
fi

echo "========================================================"
echo " Final Score: ${PASS} passed, ${FAIL} failed"
echo "========================================================"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi
