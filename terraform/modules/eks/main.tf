module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.31"

  cluster_name    = var.cluster_name
  cluster_version = var.kubernetes_version

  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  cluster_endpoint_public_access           = true
  cluster_endpoint_private_access          = true
  enable_cluster_creator_admin_permissions = true

  cluster_addons = {
    coredns    = {}
    kube-proxy = {}
    vpc-cni    = {}
    aws-ebs-csi-driver = {
      service_account_role_arn = module.ebs_csi_irsa.iam_role_arn
    }
  }

  eks_managed_node_group_defaults = {
    disk_size = 30
    # Enforce IMDSv2 with hop limit = 1 so untrusted Sandbox pods cannot query EC2 metadata (169.254.169.254)
    metadata_options = {
      http_endpoint               = "enabled"
      http_tokens                 = "required"
      http_put_response_hop_limit = 1
    }
  }

  eks_managed_node_groups = merge(
    {
      cpu_default = {
        name           = "cpu-default"
        instance_types = var.cpu_instance_types
        capacity_type  = var.cpu_capacity_type
        min_size       = var.cpu_min_size
        max_size       = var.cpu_max_size
        desired_size   = var.cpu_desired_size
      }
    },
    var.enable_gpu_node_group ? {
      gpu_slm = {
        name           = "gpu-slm"
        ami_type       = "AL2023_x86_64_NVIDIA"
        instance_types = var.gpu_instance_types
        capacity_type  = "ON_DEMAND"
        min_size       = 0
        max_size       = 1
        desired_size   = 0
        disk_size      = 50
        taints = {
          gpu = {
            key    = "nvidia.com/gpu"
            value  = "present"
            effect = "NO_SCHEDULE"
          }
        }
      }
    } : {}
  )
}

module "ebs_csi_irsa" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name_prefix      = "${var.cluster_name}-ebs-csi-"
  attach_ebs_csi_policy = true

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }
}

variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "cpu_instance_types" {
  type = list(string)
}

variable "cpu_capacity_type" {
  type = string
}

variable "cpu_desired_size" {
  type = number
}

variable "cpu_min_size" {
  type = number
}

variable "cpu_max_size" {
  type = number
}

variable "enable_gpu_node_group" {
  type = bool
}

variable "gpu_instance_types" {
  type = list(string)
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_version" {
  value = module.eks.cluster_version
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

output "oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}
