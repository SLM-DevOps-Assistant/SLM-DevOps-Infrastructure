output "role_arn" {
  description = "ARN of the GitHub Actions ECR push IAM role (set as GitHub Actions variable AWS_ROLE_ARN)."
  value       = aws_iam_role.github_actions_ecr.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions IAM OIDC provider."
  value       = local.oidc_provider_arn
}
