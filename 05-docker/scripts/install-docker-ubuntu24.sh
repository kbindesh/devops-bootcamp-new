#!/usr/bin/env bash
set -euo pipefail

echo "========================================================"
echo " Installing Docker Engine & Compose v2 on Ubuntu 24.04"
echo "========================================================"

# 1. Verify OS is Ubuntu 24.04 (noble)
if [[ -f /etc/os-release ]]; then
  . /etc/os-release
  if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "24.04" ]]; then
    echo "⚠️  Warning: Expected Ubuntu 24.04, detected ${PRETTY_NAME:-Unknown}."
  fi
fi

# 2. Remove unofficial/conflicting packages if present
echo "▶ Removing conflicting container packages (if any)..."
for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
  sudo apt-get remove -y "$pkg" >/dev/null 2>&1 || true
done

# 3. Install prerequisites & add Docker's official GPG key
echo "▶ Adding Docker's official GPG key and APT repository..."
sudo apt-get update -y
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://docker.com -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# 4. Configure Docker APT repository
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://docker.com \
  $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 5. Install Docker Engine, CLI, containerd, Buildx, and Compose v2
echo "▶ Installing docker-ce, containerd, buildx, and compose-plugin..."
sudo apt-get update -y
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# 6. Enable and start Docker systemd service
echo "▶ Enabling Docker systemd service..."
sudo systemctl enable --now docker

# 7. Configure non-root access for current user (ubuntu)
TARGET_USER="${SUDO_USER:-$USER}"
echo "▶ Adding user '${TARGET_USER}' to the 'docker' group..."
sudo usermod -aG docker "$TARGET_USER"

echo ""
echo "✅ Docker installation complete!"
echo "--------------------------------------------------------"
sudo docker --version
sudo docker compose version
echo "--------------------------------------------------------"
echo "👉 IMPORTANT: Run 'newgrp docker' or reconnect your SSH session"
echo "   so you can run 'docker' commands without sudo."
