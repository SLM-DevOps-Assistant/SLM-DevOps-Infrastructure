# Stage 1: Core cluster controllers (AWS Load Balancer Controller registers a cluster-wide
# MutatingWebhook on Services, so it MUST be Ready before installing other Helm addons).
module "eks_blueprints_addons" {
  source  = "aws-ia/eks-blueprints-addons/aws"
  version = "~> 1.19"

  cluster_name      = var.cluster_name
  cluster_endpoint  = var.cluster_endpoint
  cluster_version   = var.cluster_version
  oidc_provider_arn = var.oidc_provider_arn

  enable_aws_load_balancer_controller = true
  enable_metrics_server               = true

  # Required because nodes enforce IMDSv2 hop_limit=1, preventing pod access to 169.254.169.254
  aws_load_balancer_controller = {
    wait = true
    set = [
      {
        name  = "vpcId"
        value = var.vpc_id
      },
      {
        name  = "region"
        value = var.aws_region
      }
    ]
  }
}

# Stage 2: Secrets & GitOps addons installed only AFTER ALB Controller webhook endpoints are Ready.
module "eks_blueprints_addons_gitops" {
  source  = "aws-ia/eks-blueprints-addons/aws"
  version = "~> 1.19"

  cluster_name      = var.cluster_name
  cluster_endpoint  = var.cluster_endpoint
  cluster_version   = var.cluster_version
  oidc_provider_arn = var.oidc_provider_arn

  enable_external_secrets = var.enable_external_secrets
  enable_argocd           = var.enable_argocd

  # Least-privilege IRSA: ESO can ONLY read the exact Secrets Manager ARNs created by module.secrets
  external_secrets_secrets_manager_arns = var.secrets_manager_arns
  external_secrets_ssm_parameter_arns   = []
  external_secrets_kms_key_arns         = []

  external_secrets = {
    wait = true
  }

  argocd = {
    namespace        = "argocd"
    create_namespace = true
    wait             = true
    values           = [file("${path.module}/argocd-values.yaml")]
  }

  depends_on = [module.eks_blueprints_addons]
}
