#!/usr/bin/env bash
set -euo pipefail

KEEP_IMAGES=false
if [[ "${1:-}" == "--keep-images" ]]; then
  KEEP_IMAGES=true
fi

echo "========================================================"
echo " Resetting Docker Lab Environment"
echo "========================================================"

# 1. Stop and remove all running or stopped containers
CONTAINERS=$(docker ps -aq)
if [[ -n "$CONTAINERS" ]]; then
  echo "▶ Removing all containers..."
  docker rm -f $CONTAINERS >/dev/null
else
  echo "▶ No containers to remove."
fi

# 2. Remove all custom networks
echo "▶ Pruning custom networks..."
docker network prune -f >/dev/null

# 3. Remove all unused named and anonymous volumes
echo "▶ Pruning all volumes..."
docker volume prune -af >/dev/null

# 4. Prune images (optional full wipe vs keeping pulled base images for speed)
if [[ "$KEEP_IMAGES" == "true" ]]; then
  echo "▶ Pruning dangling images only (keeping cached base images)..."
  docker image prune -f >/dev/null
else
  echo "▶ Pruning all unused images..."
  docker image prune -af >/dev/null
fi

echo ""
echo "✅ Environment clean! Current state:"
docker system df
