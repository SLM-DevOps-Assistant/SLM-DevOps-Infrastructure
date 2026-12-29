#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORKSPACE_DIR="$(cd "${INFRA_DIR}/.." && pwd)"

AWS_REGION="${AWS_REGION:-$(terraform -chdir="${INFRA_DIR}/terraform" output -raw aws_region 2>/dev/null || echo eu-west-1)}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
export ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
export IMAGE_TAG="${IMAGE_TAG:-v1}"

ORCH_ENV="${WORKSPACE_DIR}/LangGraph-Agent-Orchestrator/.env"
SLM_ENV="${WORKSPACE_DIR}/SLM-Mock/.env"

read_env_var() {
  local file="$1"
  local key="$2"
  if [[ -f "${file}" ]]; then
    grep -E "^${key}=" "${file}" | head -n1 | cut -d'=' -f2- | tr -d '\r' || true
  fi
}

echo "==> Applying base namespace, storage class, and configmap..."
kubectl apply -f "${INFRA_DIR}/k8s/namespace.yaml"
kubectl apply -f "${INFRA_DIR}/k8s/storageclass.yaml"
kubectl apply -f "${INFRA_DIR}/k8s/configmap.yaml"

echo "==> Syncing Kubernetes Secret 'slm-devops-secrets' out-of-band (values never logged)..."
MCP_GITHUB_TOKEN="${MCP_GITHUB_TOKEN:-$(read_env_var "${ORCH_ENV}" MCP_GITHUB_TOKEN)}"
GITHUB_OAUTH_CLIENT_ID="${GITHUB_OAUTH_CLIENT_ID:-$(read_env_var "${ORCH_ENV}" GITHUB_OAUTH_CLIENT_ID)}"
GITHUB_OAUTH_CLIENT_SECRET="${GITHUB_OAUTH_CLIENT_SECRET:-$(read_env_var "${ORCH_ENV}" GITHUB_OAUTH_CLIENT_SECRET)}"
TOKEN_ENCRYPTION_KEY="${TOKEN_ENCRYPTION_KEY:-$(read_env_var "${ORCH_ENV}" TOKEN_ENCRYPTION_KEY)}"
LLM_API_KEY="${LLM_API_KEY:-$(read_env_var "${ORCH_ENV}" LLM_API_KEY)}"
DEEPSEEK_API_KEY="${DEEPSEEK_API_KEY:-$(read_env_var "${SLM_ENV}" DEEPSEEK_API_KEY)}"

kubectl create secret generic slm-devops-secrets \
  --namespace slm-devops \
  --from-literal="MCP_GITHUB_TOKEN=${MCP_GITHUB_TOKEN}" \
  --from-literal="GITHUB_OAUTH_CLIENT_ID=${GITHUB_OAUTH_CLIENT_ID}" \
  --from-literal="GITHUB_OAUTH_CLIENT_SECRET=${GITHUB_OAUTH_CLIENT_SECRET}" \
  --from-literal="TOKEN_ENCRYPTION_KEY=${TOKEN_ENCRYPTION_KEY}" \
  --from-literal="LLM_API_KEY=${LLM_API_KEY:-internal-key}" \
  --from-literal="DEEPSEEK_API_KEY=${DEEPSEEK_API_KEY}" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Applying stateful & internal services..."
kubectl apply -f "${INFRA_DIR}/k8s/redis.yaml"
kubectl apply -f "${INFRA_DIR}/k8s/github-mcp.yaml"

for manifest in sandbox-mcp.yaml slm-inference.yaml orchestrator.yaml chat-ui.yaml; do
  envsubst '${ECR_REGISTRY} ${IMAGE_TAG}' < "${INFRA_DIR}/k8s/${manifest}" | kubectl apply -f -
done

kubectl apply -f "${INFRA_DIR}/k8s/network-policies.yaml"
kubectl apply -f "${INFRA_DIR}/k8s/ingress.yaml"

echo "==> Waiting for deployments in namespace 'slm-devops'..."
kubectl rollout status deployment/github-mcp-server      -n slm-devops --timeout=180s
kubectl rollout status deployment/sandbox-mcp-server     -n slm-devops --timeout=180s
kubectl rollout status deployment/slm-inference          -n slm-devops --timeout=180s
kubectl rollout status deployment/langgraph-orchestrator -n slm-devops --timeout=180s
kubectl rollout status deployment/chat-ui                -n slm-devops --timeout=180s

echo "==> Ingress address:"
kubectl get ingress slm-devops-ingress -n slm-devops
