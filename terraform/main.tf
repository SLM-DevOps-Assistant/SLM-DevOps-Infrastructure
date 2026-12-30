module "vpc" {
  source = "./modules/vpc"

  name                 = var.cluster_name
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}

module "ecr" {
  source = "./modules/ecr"

  repository_names = var.ecr_repositories
}

module "github_oidc" {
  source = "./modules/github_oidc"

  name                 = var.cluster_name
  create_oidc_provider = var.create_github_oidc_provider
  allowed_subjects = [
    "repo:${var.github_org}/*:ref:refs/heads/main",
    "repo:${var.github_org}@*/*:ref:refs/heads/main",
  ]
  ecr_repository_arns = module.ecr.repository_arns
}

module "eks" {
  source = "./modules/eks"

  cluster_name                 = var.cluster_name
  kubernetes_version           = var.kubernetes_version
  vpc_id                       = module.vpc.vpc_id
  subnet_ids                   = module.vpc.private_subnets
  cpu_instance_types           = var.cpu_instance_types
  cpu_capacity_type            = var.cpu_capacity_type
  cpu_desired_size             = var.cpu_desired_size
  cpu_min_size                 = var.cpu_min_size
  cpu_max_size                 = var.cpu_max_size
  enable_gpu_node_group        = var.enable_gpu_node_group
  gpu_instance_types           = var.gpu_instance_types
  cluster_admin_principal_arns = var.cluster_admin_principal_arns
}

module "secrets" {
  source = "./modules/secrets"

  secret_prefix           = var.secret_prefix
  environment             = var.environment
  recovery_window_in_days = var.secret_recovery_window_in_days
}

module "addons" {
  source = "./modules/addons"

  cluster_name            = module.eks.cluster_name
  cluster_endpoint        = module.eks.cluster_endpoint
  cluster_version         = module.eks.cluster_version
  oidc_provider_arn       = module.eks.oidc_provider_arn
  vpc_id                  = module.vpc.vpc_id
  aws_region              = var.aws_region
  enable_external_secrets = true
  secrets_manager_arns    = module.secrets.secret_arns
  enable_argocd           = var.enable_argocd
}

module "cloudfront" {
  source = "./modules/cloudfront"

  name              = var.cluster_name
  enabled           = var.enable_cloudfront
  alb_origin_domain = var.alb_origin_domain
}

