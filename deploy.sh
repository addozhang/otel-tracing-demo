#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="otel-demo"
NAMESPACE="otel-demo"
CONSUMER_PORT="${CONSUMER_PORT:-8080}"
JAEGER_PORT="${JAEGER_PORT:-16686}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# -----------------------------------------------------------
# 1. Check prerequisites
# -----------------------------------------------------------
info "Checking prerequisites..."
for cmd in docker kubectl k3d; do
  command -v "$cmd" &>/dev/null || error "$cmd is not installed. Please install it first."
done
info "All prerequisites found."

# Check port availability
for port in "$CONSUMER_PORT" "$JAEGER_PORT"; do
  if ss -tlnp 2>/dev/null | grep -q ":${port} "; then
    warn "Port $port is already in use."
    if [ "$port" = "$CONSUMER_PORT" ]; then
      CONSUMER_PORT=9080
      warn "Falling back to port $CONSUMER_PORT for Consumer API."
    elif [ "$port" = "$JAEGER_PORT" ]; then
      JAEGER_PORT=16687
      warn "Falling back to port $JAEGER_PORT for Jaeger UI."
    fi
  fi
done

# -----------------------------------------------------------
# 2. Create k3d cluster
# -----------------------------------------------------------
if k3d cluster list 2>/dev/null | grep -q "$CLUSTER_NAME"; then
  warn "Cluster '$CLUSTER_NAME' already exists. Deleting and recreating..."
  k3d cluster delete "$CLUSTER_NAME"
fi

info "Creating k3d cluster '$CLUSTER_NAME'..."
k3d cluster create "$CLUSTER_NAME" --wait

info "Cluster created. Setting kubectl context..."
kubectl config use-context "k3d-${CLUSTER_NAME}"

# -----------------------------------------------------------
# 3. Build Docker images
# -----------------------------------------------------------
info "Building Provider image..."
docker build -t provider:latest ./provider

info "Building Consumer image..."
docker build -t consumer:latest ./consumer

# -----------------------------------------------------------
# 4. Import images into k3d
# -----------------------------------------------------------
info "Importing images into k3d cluster..."
k3d image import provider:latest consumer:latest -c "$CLUSTER_NAME"

# -----------------------------------------------------------
# 5. Apply Kubernetes manifests
# -----------------------------------------------------------
info "Applying Kubernetes manifests..."
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/jaeger.yaml
kubectl apply -f k8s/otel-collector.yaml
kubectl apply -f k8s/provider.yaml
kubectl apply -f k8s/consumer.yaml

# -----------------------------------------------------------
# 6. Wait for pods to be ready
# -----------------------------------------------------------
info "Waiting for pods to be ready..."
kubectl wait --for=condition=ready pod -l app=jaeger        -n "$NAMESPACE" --timeout=120s
kubectl wait --for=condition=ready pod -l app=otel-collector -n "$NAMESPACE" --timeout=120s
kubectl wait --for=condition=ready pod -l app=provider       -n "$NAMESPACE" --timeout=120s
kubectl wait --for=condition=ready pod -l app=consumer       -n "$NAMESPACE" --timeout=120s
info "All pods are ready."

# -----------------------------------------------------------
# 7. Set up port-forwards
# -----------------------------------------------------------
info "Setting up port-forwards..."

pkill -f "kubectl port-forward.*${NAMESPACE}" 2>/dev/null || true
sleep 1

kubectl port-forward svc/jaeger  "${JAEGER_PORT}:16686"   -n "$NAMESPACE" &>/dev/null &
kubectl port-forward svc/consumer "${CONSUMER_PORT}:8080"  -n "$NAMESPACE" &>/dev/null &
sleep 3

# -----------------------------------------------------------
# 8. Print access info
# -----------------------------------------------------------
echo ""
info "============================================="
info "  OTel Tracing Demo is running!"
info "============================================="
echo ""
echo "  Consumer API: http://localhost:${CONSUMER_PORT}/api/greet?name=World"
echo "  Jaeger UI:    http://localhost:${JAEGER_PORT}"
echo ""
echo "  Sample command:"
echo "    curl http://localhost:${CONSUMER_PORT}/api/greet?name=OpenTelemetry"
echo ""

# -----------------------------------------------------------
# 9. Run a test curl
# -----------------------------------------------------------
info "Running test request..."
sleep 2
if response=$(curl -sf "http://localhost:${CONSUMER_PORT}/api/greet?name=OpenTelemetry"); then
  echo "$response" | python3 -m json.tool 2>/dev/null || echo "$response"
  echo ""
  info "✅ Request succeeded! Check traces at: http://localhost:${JAEGER_PORT}"
  info "   Select service 'consumer' or 'provider' and click 'Find Traces'."
else
  warn "Test request failed. Services may still be starting up."
  warn "Try manually: curl http://localhost:${CONSUMER_PORT}/api/greet?name=Test"
fi

echo ""
info "To clean up, run: ./cleanup.sh"
