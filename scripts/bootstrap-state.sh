#!/usr/bin/env bash
set -euo pipefail

# Day-0 one-time bootstrap for Layer 1 Terraform CI/CD:
#   1. Creates a private, versioned, encrypted S3 bucket for remote Terraform state.
#   2. Ensures the GitHub Actions IAM OIDC provider exists in AWS.
#   3. Creates the GitHub Actions Terraform IAM Role scoped strictly to this repository.

AWS_REGION="${AWS_REGION:-eu-west-1}"
GITHUB_ORG="${GITHUB_ORG:-SLM-DevOps-Assistant}"
GITHUB_REPO="${GITHUB_REPO:-SLM-DevOps-Infrastructure}"
CLUSTER_NAME="${CLUSTER_NAME:-slm-devops-eks}"

AWS_ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
STATE_BUCKET="${TF_STATE_BUCKET:-slm-devops-tfstate-${AWS_ACCOUNT_ID}-${AWS_REGION}}"
ROLE_NAME="${CLUSTER_NAME}-github-actions-terraform"

echo "==> 1. Ensuring S3 remote state bucket '${STATE_BUCKET}' exists in ${AWS_REGION}..."
if aws s3api head-bucket --bucket "${STATE_BUCKET}" 2>/dev/null; then
  echo "    Bucket already exists."
else
  if [[ "${AWS_REGION}" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "${STATE_BUCKET}" --region "${AWS_REGION}"
  else
    aws s3api create-bucket --bucket "${STATE_BUCKET}" --region "${AWS_REGION}" \
      --create-bucket-configuration LocationConstraint="${AWS_REGION}"
  fi
fi

aws s3api put-public-access-block --bucket "${STATE_BUCKET}" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws s3api put-bucket-versioning --bucket "${STATE_BUCKET}" \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption --bucket "${STATE_BUCKET}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

echo "==> 2. Ensuring GitHub Actions IAM OIDC provider exists..."
OIDC_ARN="arn:aws:iam::${AWS_ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
if aws iam get-open-id-connect-provider --open-id-connect-provider-arn "${OIDC_ARN}" >/dev/null 2>&1; then
  echo "    OIDC provider already exists: ${OIDC_ARN}"
else
  aws iam create-open-id-connect-provider \
    --url "https://token.actions.githubusercontent.com" \
    --client-id-list "sts.amazonaws.com" \
    --thumbprint-list "6938fd4d98bab03faadb97b34396831e3780aea1" "1c58a3a8518e8759bf075b76b750d4f2df264fcd" >/dev/null
  echo "    Created OIDC provider: ${OIDC_ARN}"
fi

echo "==> 3. Creating/updating IAM Role '${ROLE_NAME}' for GitHub Actions Terraform..."
TRUST_POLICY="$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Federated": "${OIDC_ARN}" },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": [
            "repo:${GITHUB_ORG}/${GITHUB_REPO}:*",
            "repo:${GITHUB_ORG}@*/${GITHUB_REPO}@*:*"
          ]
        }
      }
    }
  ]
}
EOF
)"

if aws iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "${ROLE_NAME}" --policy-document "${TRUST_POLICY}"
else
  aws iam create-role \
    --role-name "${ROLE_NAME}" \
    --description "OIDC role assumed by GitHub Actions in ${GITHUB_ORG}/${GITHUB_REPO} to run Terraform." \
    --assume-role-policy-document "${TRUST_POLICY}" >/dev/null
fi

# Note: Terraform provisions VPC, EKS, IAM/IRSA, ECR, Secrets Manager, and CloudFront.
aws iam attach-role-policy \
  --role-name "${ROLE_NAME}" \
  --policy-arn "arn:aws:iam::aws:policy/AdministratorAccess"

ROLE_ARN="$(aws iam get-role --role-name "${ROLE_NAME}" --query 'Role.Arn' --output text)"

echo ""
echo "==> Bootstrap complete! Configure these GitHub Variables on ${GITHUB_ORG}/${GITHUB_REPO}:"
echo ""
echo "  gh variable set AWS_REGION      -R ${GITHUB_ORG}/${GITHUB_REPO} --body \"${AWS_REGION}\""
echo "  gh variable set TF_STATE_BUCKET -R ${GITHUB_ORG}/${GITHUB_REPO} --body \"${STATE_BUCKET}\""
echo "  gh variable set TF_AWS_ROLE_ARN -R ${GITHUB_ORG}/${GITHUB_REPO} --body \"${ROLE_ARN}\""
echo ""
echo "Then create a GitHub Environment named 'production' with Required Reviewers before running the workflow."
