#!/usr/bin/env bash
set -euo pipefail

echo "========================================================"
echo " EC2 Docker Workshop Pre-Flight Check"
echo "========================================================"

PASS=0
FAIL=0

check_pass() { echo "✅ PASS: $1"; PASS=$((PASS + 1)); }
check_fail() { echo "❌ FAIL: $1"; FAIL=$((FAIL + 1)); }

# 1. Check Docker CLI
if command -v docker >/dev/null 2>&1; then
  check_pass "Docker CLI installed ($(docker --version))"
else
  check_fail "Docker CLI not found. Run ./scripts/install-docker-ubuntu24.sh"
fi

# 2. Check Docker Daemon & Non-Root Access
if docker info >/dev/null 2>&1; then
  check_pass "Docker daemon is running and accessible without sudo"
else
  check_fail "Cannot connect to Docker daemon without sudo. Run 'newgrp docker' or check 'sudo systemctl status docker'"
fi

# 3. Check Docker Compose v2
if docker compose version >/dev/null 2>&1; then
  check_pass "Docker Compose v2 installed ($(docker compose version --short))"
else
  check_fail "Docker Compose v2 plugin not found"
fi

# 4. Check Free Disk Space on / (require at least 5GB)
AVAIL_GB=$(df -BG / | awk 'NR==2 {gsub("G",""); print $4}')
if [[ "$AVAIL_GB" -ge 5 ]]; then
  check_pass "Sufficient root disk space (${AVAIL_GB}GB available)"
else
  check_fail "Low disk space (${AVAIL_GB}GB available). Recommend at least 5GB free"
fi

# 5. Check Required Lab Ports Are Free
REQUIRED_PORTS=(8080 8081 5000 5432)
for port in "${REQUIRED_PORTS[@]}"; do
  if ss -tuln | grep -q ":${port} "; then
    check_fail "Port ${port} is already in use on this host"
  else
    check_pass "Port ${port} is free"
  fi
done

# 6. Display EC2 Public IP (via IMDSv2) for browser testing convenience
TOKEN=$(curl -s -X PUT "http://169.254.169" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
if [[ -n "$TOKEN" ]]; then
  PUBLIC_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169 || true)
  if [[ -n "$PUBLIC_IP" ]]; then
    echo "ℹ️  EC2 Public IPv4: ${PUBLIC_IP} (Ensure Security Group allows TCP 8080, 8081, 5000)"
  fi
fi

echo "========================================================"
echo " Summary: ${PASS} passed, ${FAIL} failed"
echo "========================================================"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi
