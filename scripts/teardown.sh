#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INFRA_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "==> Deleting Kubernetes Ingress first so AWS Load Balancer Controller removes the ALB cleanly..."
kubectl delete ingress slm-devops-ingress -n slm-devops --ignore-not-found=true || true
kubectl delete namespace slm-devops --ignore-not-found=true --wait=true || true

echo "==> Waiting 20s for AWS ENI/ALB cleanup..."
sleep 20

echo "==> Destroying Terraform infrastructure..."
terraform -chdir="${INFRA_DIR}/terraform" destroy -auto-approve

