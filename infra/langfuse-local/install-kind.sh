#!/usr/bin/env bash
set -euo pipefail

RELEASE_NAME="${RELEASE_NAME:-langfuse}"
NAMESPACE="${NAMESPACE:-langfuse}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_FILE="${SCRIPT_DIR}/values.kind.example.yaml"
GENERATED_FILE="${SCRIPT_DIR}/values.kind.generated.yaml"
FORCE_REGENERATE="${FORCE_REGENERATE:-false}"

for cmd in kubectl helm openssl sed; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "Missing required command: ${cmd}" >&2
    exit 1
  fi
done

if [[ ! -f "${TEMPLATE_FILE}" ]]; then
  echo "Template file not found: ${TEMPLATE_FILE}" >&2
  exit 1
fi

if [[ ! -f "${GENERATED_FILE}" || "${FORCE_REGENERATE}" == "true" ]]; then
  SALT="$(openssl rand -hex 16)"
  ENCRYPTION_KEY="$(openssl rand -hex 32)"
  NEXTAUTH_SECRET="$(openssl rand -hex 32)"
  POSTGRES_PASSWORD="$(openssl rand -hex 16)"
  CLICKHOUSE_PASSWORD="$(openssl rand -hex 16)"
  REDIS_PASSWORD="$(openssl rand -hex 16)"
  S3_ROOT_PASSWORD="$(openssl rand -hex 16)"

  cp "${TEMPLATE_FILE}" "${GENERATED_FILE}"
  sed -i.bak "s/__SALT__/${SALT}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__ENCRYPTION_KEY__/${ENCRYPTION_KEY}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__NEXTAUTH_SECRET__/${NEXTAUTH_SECRET}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__POSTGRES_PASSWORD__/${POSTGRES_PASSWORD}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__CLICKHOUSE_PASSWORD__/${CLICKHOUSE_PASSWORD}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__REDIS_PASSWORD__/${REDIS_PASSWORD}/g" "${GENERATED_FILE}"
  sed -i.bak "s/__S3_ROOT_PASSWORD__/${S3_ROOT_PASSWORD}/g" "${GENERATED_FILE}"
  rm -f "${GENERATED_FILE}.bak"
fi

kubectl get namespace "${NAMESPACE}" >/dev/null 2>&1 || kubectl create namespace "${NAMESPACE}"

helm repo add langfuse https://langfuse.github.io/langfuse-k8s >/dev/null 2>&1 || true
helm repo update >/dev/null

helm upgrade --install "${RELEASE_NAME}" langfuse/langfuse \
  --namespace "${NAMESPACE}" \
  --values "${GENERATED_FILE}"

echo
echo "Langfuse deployed."
echo "Generated values: ${GENERATED_FILE}"
echo "Access locally:"
echo "  kubectl port-forward -n ${NAMESPACE} svc/${RELEASE_NAME}-web 3000:3000"
echo "Then open http://localhost:3000"
