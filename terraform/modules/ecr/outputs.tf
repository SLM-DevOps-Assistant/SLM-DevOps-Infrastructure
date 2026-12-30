output "repository_urls" {
  description = "Map of ECR repository name to full registry URL."
  value       = { for k, mod in module.ecr : k => mod.repository_url }
}

output "repository_arns" {
  description = "List of ECR repository ARNs for least-privilege IAM policies."
  value       = [for mod in module.ecr : mod.repository_arn]
}

