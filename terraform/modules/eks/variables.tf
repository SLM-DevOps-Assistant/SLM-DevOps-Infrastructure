variable "cluster_name" {
  description = "Name of the Amazon EKS cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes control plane version."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC hosting the EKS cluster."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnet IDs for EKS worker nodes."
  type        = list(string)
}

variable "cpu_instance_types" {
  description = "EC2 instance types for the general CPU managed node group."
  type        = list(string)
}

variable "cpu_capacity_type" {
  description = "EC2 capacity type for CPU nodes (ON_DEMAND or SPOT)."
  type        = string
}

variable "cpu_desired_size" {
  description = "Desired number of CPU worker nodes."
  type        = number
}

variable "cpu_min_size" {
  description = "Minimum number of CPU worker nodes."
  type        = number
}

variable "cpu_max_size" {
  description = "Maximum number of CPU worker nodes."
  type        = number
}

variable "enable_gpu_node_group" {
  description = "Whether to attach an optional GPU managed node group."
  type        = bool
}

variable "gpu_instance_types" {
  description = "EC2 GPU instance types when enable_gpu_node_group is true."
  type        = list(string)
}

variable "cluster_admin_principal_arns" {
  description = "Additional IAM user/role ARNs granted EKS cluster admin access (for local kubectl access alongside CI)."
  type        = list(string)
  default     = []
}

