#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="otel-demo"

GREEN='\033[0;32m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $*"; }

# -----------------------------------------------------------
# 1. Kill port-forwards
# -----------------------------------------------------------
info "Killing port-forwards..."
pkill -f "kubectl port-forward.*otel-demo" 2>/dev/null || true

# -----------------------------------------------------------
# 2. Delete k3d cluster
# -----------------------------------------------------------
info "Deleting k3d cluster '$CLUSTER_NAME'..."
k3d cluster delete "$CLUSTER_NAME" 2>/dev/null || true

# -----------------------------------------------------------
# 3. Clean up Docker images (optional)
# -----------------------------------------------------------
info "Cleaning up Docker images..."
docker rmi provider:latest 2>/dev/null || true
docker rmi consumer:latest 2>/dev/null || true

echo ""
info "Cleanup complete!"
