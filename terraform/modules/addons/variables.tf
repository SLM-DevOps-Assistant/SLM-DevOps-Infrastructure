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

