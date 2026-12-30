variable "aws_region" {
  description = "AWS region where the EKS cluster, VPC, and ECR repositories are provisioned."
  type        = string
  default     = "eu-west-1"
}

variable "environment" {
  description = "Deployment environment label (e.g., dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "cluster_name" {
  description = "Name of the Amazon EKS cluster."
  type        = string
  default     = "slm-devops-eks"
}

variable "kubernetes_version" {
  description = "Kubernetes control plane version (kept in AWS EKS Standard Support)."
  type        = string
  default     = "1.33"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the cluster VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Two Availability Zones used for ALB and EKS subnets."
  type        = list(string)
  default     = ["eu-west-1a", "eu-west-1b"]
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs (hosts ONLY the AWS ALB and NAT Gateway)."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs (hosts all EKS worker nodes and application/sandbox pods)."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "cpu_instance_types" {
  description = "EC2 instance types for the general CPU managed node group (must be Free-Tier eligible on AWS Free Plan)."
  type        = list(string)
  default     = ["m7i-flex.large"]
}

variable "cpu_capacity_type" {
  description = "Capacity type for CPU worker nodes: ON_DEMAND or SPOT."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.cpu_capacity_type)
    error_message = "cpu_capacity_type must be either ON_DEMAND or SPOT."
  }
}

variable "cpu_desired_size" {
  description = "Desired number of CPU worker nodes."
  type        = number
  default     = 2
}

variable "cpu_min_size" {
  description = "Minimum number of CPU worker nodes."
  type        = number
  default     = 1
}

variable "cpu_max_size" {
  description = "Maximum number of CPU worker nodes."
  type        = number
  default     = 3
}

variable "enable_gpu_node_group" {
  description = "Whether to provision an optional GPU node group for vLLM SLM inference (requires AWS G/VT quota > 0)."
  type        = bool
  default     = false
}

variable "gpu_instance_types" {
  description = "EC2 GPU instance types when enable_gpu_node_group is true."
  type        = list(string)
  default     = ["g4dn.xlarge"]
}

variable "ecr_repositories" {
  description = "Private Amazon ECR repository names for the platform microservices."
  type        = list(string)
  default = [
    "slm-devops/chat-ui",
    "slm-devops/orchestrator",
    "slm-devops/sandbox-mcp",
    "slm-devops/slm-inference",
  ]
}

variable "enable_cloudfront" {
  description = "Whether to provision an HTTPS CloudFront edge distribution in front of the EKS ALB."
  type        = bool
  default     = false
}

variable "alb_origin_domain" {
  description = "Public DNS hostname of the EKS ALB (set once Ingress is deployed and enable_cloudfront is true)."
  type        = string
  default     = ""
}

variable "secret_prefix" {
  description = "Prefix for AWS Secrets Manager secret names synced by External Secrets Operator."
  type        = string
  default     = "slm-devops"
}

variable "secret_recovery_window_in_days" {
  description = "Days before deleted AWS Secrets Manager secrets are purged (0 for dev teardown/redeploy; 7-30 for prod)."
  type        = number
  default     = 0
}

variable "github_org" {
  description = "GitHub organization or username owning the microservice repositories."
  type        = string
  default     = "SLM-DevOps-Assistant"
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub Actions IAM OIDC provider in AWS (set false if already created in this AWS account)."
  type        = bool
  default     = true
}

variable "enable_argocd" {
  description = "Whether to install Argo CD in EKS for GitOps continuous delivery."
  type        = bool
  default     = true
}

variable "cluster_admin_principal_arns" {
  description = "Additional IAM user/role ARNs granted EKS cluster admin access for kubectl."
  type        = list(string)
  default     = ["arn:aws:iam::240797212774:user/junaid"]
}

