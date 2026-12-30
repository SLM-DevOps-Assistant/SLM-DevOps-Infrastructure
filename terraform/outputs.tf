output "aws_region" {
  description = "AWS region where infrastructure is deployed."
  value       = var.aws_region
}

output "cluster_name" {
  description = "Amazon EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Amazon EKS Kubernetes API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "ecr_repository_urls" {
  description = "Map of ECR repository name to full registry URI."
  value       = module.ecr.repository_urls
}

output "configure_kubectl_command" {
  description = "Command to configure local kubectl access to the EKS cluster."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "cloudfront_url" {
  description = "Public HTTPS URL fronted by CloudFront (empty when disabled)."
  value       = module.cloudfront.cloudfront_url
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (empty when disabled)."
  value       = module.cloudfront.cloudfront_distribution_id
}

output "orchestrator_secret_name" {
  description = "AWS Secrets Manager secret name for langgraph-orchestrator."
  value       = module.secrets.orchestrator_secret_name
}

output "slm_inference_secret_name" {
  description = "AWS Secrets Manager secret name for slm-inference."
  value       = module.secrets.slm_inference_secret_name
}

output "github_actions_ecr_role_arn" {
  description = "IAM Role ARN to set as GitHub Actions variable AWS_ROLE_ARN for keyless OIDC ECR pushes."
  value       = module.github_oidc.role_arn
}

output "argocd_port_forward_command" {
  description = "Command to access the private Argo CD UI locally via port-forward."
  value       = "kubectl port-forward svc/argo-cd-argocd-server -n argocd 8080:443"
}

