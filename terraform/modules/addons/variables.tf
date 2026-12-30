variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
}

variable "cluster_endpoint" {
  description = "API endpoint of the EKS cluster."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version of the EKS cluster."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster OIDC provider."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID passed explicitly to AWS Load Balancer Controller (IMDSv2 hop_limit=1 safe)."
  type        = string
}

variable "aws_region" {
  description = "AWS region passed explicitly to AWS Load Balancer Controller."
  type        = string
}

variable "enable_external_secrets" {
  description = "Whether to install External Secrets Operator (ESO) with least-privilege IRSA for AWS Secrets Manager."
  type        = bool
  default     = true
}

variable "secrets_manager_arns" {
  description = "Exact AWS Secrets Manager ARNs that ESO's IRSA role is allowed to read."
  type        = list(string)
  default     = []
}

variable "enable_argocd" {
  description = "Whether to install Argo CD for GitOps continuous delivery."
  type        = bool
  default     = true
}

