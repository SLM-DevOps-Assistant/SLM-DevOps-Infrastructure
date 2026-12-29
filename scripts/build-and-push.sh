#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORKSPACE_DIR="$(cd "${INFRA_DIR}/.." && pwd)"

AWS_REGION="${AWS_REGION:-$(terraform -chdir="${INFRA_DIR}/terraform" output -raw aws_region 2>/dev/null || echo eu-west-1)}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
IMAGE_TAG="${IMAGE_TAG:-v1}"

echo "==> Logging into Amazon ECR (${ECR_REGISTRY})..."
aws ecr get-login-password --region "${AWS_REGION}" | \
  docker login --username AWS --password-stdin "${ECR_REGISTRY}"

build_and_push() {
  local repo_dir="$1"
  local ecr_name="$2"
  local image="${ECR_REGISTRY}/${ecr_name}:${IMAGE_TAG}"

  echo "==> Building ${image} from ${repo_dir}..."
  docker build -t "${image}" "${WORKSPACE_DIR}/${repo_dir}"

  echo "==> Pushing ${image}..."
  docker push "${image}"
}

build_and_push "Chat-UI-Assistant"            "slm-devops/chat-ui"
build_and_push "LangGraph-Agent-Orchestrator" "slm-devops/orchestrator"
build_and_push "Sandbox-MCP-Server"           "slm-devops/sandbox-mcp"
build_and_push "SLM-Mock"                     "slm-devops/slm-inference"

echo "==> All 4 images pushed to ${ECR_REGISTRY} with tag '${IMAGE_TAG}'."

