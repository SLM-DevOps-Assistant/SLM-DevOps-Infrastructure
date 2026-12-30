#!/usr/bin/env bash
set -euo pipefail

# Populates AWS Secrets Manager secret values out-of-band (never stored in Git or Terraform state).
# Reads values from environment variables first, falling back to local .env files.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORKSPACE_DIR="$(cd "${INFRA_DIR}/.." && pwd)"
TF_DIR="${INFRA_DIR}/terraform"

AWS_REGION="${AWS_REGION:-$(terraform -chdir="${TF_DIR}" output -raw aws_region 2>/dev/null || echo eu-west-1)}"
ORCH_SECRET_NAME="${ORCH_SECRET_NAME:-$(terraform -chdir="${TF_DIR}" output -raw orchestrator_secret_name 2>/dev/null || echo slm-devops/orchestrator)}"
SLM_SECRET_NAME="${SLM_SECRET_NAME:-$(terraform -chdir="${TF_DIR}" output -raw slm_inference_secret_name 2>/dev/null || echo slm-devops/slm-inference)}"

# Support both monorepo directory names and standalone repo directory names
if [[ -f "${WORKSPACE_DIR}/agent_orchestrator/.env" ]]; then
  ORCH_ENV="${WORKSPACE_DIR}/agent_orchestrator/.env"
else
  ORCH_ENV="${WORKSPACE_DIR}/LangGraph-Agent-Orchestrator/.env"
fi

if [[ -f "${WORKSPACE_DIR}/mock_slm/.env" ]]; then
  SLM_ENV="${WORKSPACE_DIR}/mock_slm/.env"
else
  SLM_ENV="${WORKSPACE_DIR}/SLM-Mock/.env"
fi

read_env_var() {
  local file="$1"
  local key="$2"
  if [[ -f "${file}" ]]; then
    grep -E "^${key}=" "${file}" | head -n1 | cut -d'=' -f2- | tr -d '\r' || true
  fi
}

MCP_GITHUB_TOKEN="${MCP_GITHUB_TOKEN:-$(read_env_var "${ORCH_ENV}" MCP_GITHUB_TOKEN)}"
GITHUB_OAUTH_CLIENT_ID="${GITHUB_OAUTH_CLIENT_ID:-$(read_env_var "${ORCH_ENV}" GITHUB_OAUTH_CLIENT_ID)}"
GITHUB_OAUTH_CLIENT_SECRET="${GITHUB_OAUTH_CLIENT_SECRET:-$(read_env_var "${ORCH_ENV}" GITHUB_OAUTH_CLIENT_SECRET)}"
GITLAB_OAUTH_CLIENT_ID="${GITLAB_OAUTH_CLIENT_ID:-$(read_env_var "${ORCH_ENV}" GITLAB_OAUTH_CLIENT_ID)}"
GITLAB_OAUTH_CLIENT_SECRET="${GITLAB_OAUTH_CLIENT_SECRET:-$(read_env_var "${ORCH_ENV}" GITLAB_OAUTH_CLIENT_SECRET)}"
TOKEN_ENCRYPTION_KEY="${TOKEN_ENCRYPTION_KEY:-$(read_env_var "${ORCH_ENV}" TOKEN_ENCRYPTION_KEY)}"
LLM_API_KEY="${LLM_API_KEY:-$(read_env_var "${ORCH_ENV}" LLM_API_KEY)}"
LLM_API_KEY="${LLM_API_KEY:-internal-key}"
DEEPSEEK_API_KEY="${DEEPSEEK_API_KEY:-$(read_env_var "${SLM_ENV}" DEEPSEEK_API_KEY)}"

# Safely serialize JSON via python3 (avoids shell escaping issues and never echoes secret values)
ORCH_JSON="$(
  MCP_GITHUB_TOKEN="${MCP_GITHUB_TOKEN}" \
  GITHUB_OAUTH_CLIENT_ID="${GITHUB_OAUTH_CLIENT_ID}" \
  GITHUB_OAUTH_CLIENT_SECRET="${GITHUB_OAUTH_CLIENT_SECRET}" \
  GITLAB_OAUTH_CLIENT_ID="${GITLAB_OAUTH_CLIENT_ID}" \
  GITLAB_OAUTH_CLIENT_SECRET="${GITLAB_OAUTH_CLIENT_SECRET}" \
  TOKEN_ENCRYPTION_KEY="${TOKEN_ENCRYPTION_KEY}" \
  LLM_API_KEY="${LLM_API_KEY}" \
  python3 -c '
import json, os
keys = [
  "MCP_GITHUB_TOKEN",
  "GITHUB_OAUTH_CLIENT_ID",
  "GITHUB_OAUTH_CLIENT_SECRET",
  "GITLAB_OAUTH_CLIENT_ID",
  "GITLAB_OAUTH_CLIENT_SECRET",
  "TOKEN_ENCRYPTION_KEY",
  "LLM_API_KEY",
]
print(json.dumps({k: os.environ.get(k, "") for k in keys}))
'
)"

SLM_JSON="$(
  DEEPSEEK_API_KEY="${DEEPSEEK_API_KEY}" \
  python3 -c 'import json, os; print(json.dumps({"DEEPSEEK_API_KEY": os.environ.get("DEEPSEEK_API_KEY", "")}))'
)"

echo "==> Updating AWS Secrets Manager secret '${ORCH_SECRET_NAME}' in ${AWS_REGION} (values hidden)..."
aws secretsmanager put-secret-value \
  --region "${AWS_REGION}" \
  --secret-id "${ORCH_SECRET_NAME}" \
  --secret-string "${ORCH_JSON}" \
  --query 'VersionId' --output text >/dev/null

echo "==> Updating AWS Secrets Manager secret '${SLM_SECRET_NAME}' in ${AWS_REGION} (values hidden)..."
aws secretsmanager put-secret-value \
  --region "${AWS_REGION}" \
  --secret-id "${SLM_SECRET_NAME}" \
  --secret-string "${SLM_JSON}" \
  --query 'VersionId' --output text >/dev/null

echo "==> Secrets synced to AWS Secrets Manager. External Secrets Operator will sync them into EKS automatically."
