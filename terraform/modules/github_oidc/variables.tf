variable "name" {
  description = "Prefix used for IAM role and policy naming."
  type        = string
}

variable "create_oidc_provider" {
  description = "Create the GitHub Actions IAM OIDC provider in AWS (set false if one already exists in the AWS account)."
  type        = bool
  default     = true
}

variable "allowed_subjects" {
  description = "List of GitHub OIDC sub claims allowed to assume this role (e.g., repo:ORG/*:ref:refs/heads/main)."
  type        = list(string)
}

variable "ecr_repository_arns" {
  description = "Exact Amazon ECR repository ARNs that GitHub Actions is allowed to push images to."
  type        = list(string)
}
