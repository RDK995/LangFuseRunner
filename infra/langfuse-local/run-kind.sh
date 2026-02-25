#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-langfuse-local}"
CONTEXT_NAME="kind-${CLUSTER_NAME}"
RELEASE_NAME="${RELEASE_NAME:-langfuse}"
NAMESPACE="${NAMESPACE:-langfuse}"
LOCAL_PORT="${LOCAL_PORT:-3000}"
SERVICE_PORT="${SERVICE_PORT:-3000}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for cmd in kind kubectl helm docker; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Missing required command: ${cmd}" >&2
    exit 1
  fi
done

if ! docker info >/dev/null 2>&1; then
  echo "Docker is not running. Start Docker/Colima and retry." >&2
  exit 1
fi

if ! kind get clusters | rg -x "${CLUSTER_NAME}" >/dev/null 2>&1; then
  kind create cluster --name "${CLUSTER_NAME}"
fi

kubectl config use-context "${CONTEXT_NAME}" >/dev/null

"${SCRIPT_DIR}/install-kind.sh"

echo "Waiting for Langfuse web deployment to become ready..."
kubectl rollout status deployment/"${RELEASE_NAME}"-web -n "${NAMESPACE}" --timeout=10m

echo "Waiting for endpoint ${RELEASE_NAME}-web to be assigned..."
for _ in $(seq 1 120); do
  endpoints="$(kubectl get endpoints -n "${NAMESPACE}" "${RELEASE_NAME}"-web -o jsonpath='{.subsets[*].addresses[*].ip}' || true)"
  if [[ -n "${endpoints}" ]]; then
    break
  fi
  sleep 2
done

if [[ -z "${endpoints:-}" ]]; then
  echo "Timed out waiting for service endpoints on ${RELEASE_NAME}-web." >&2
  exit 1
fi

echo "Langfuse is ready."
echo "Open: http://localhost:${LOCAL_PORT}"
echo "Press Ctrl+C to stop port-forward."
kubectl port-forward -n "${NAMESPACE}" svc/"${RELEASE_NAME}"-web "${LOCAL_PORT}:${SERVICE_PORT}"
