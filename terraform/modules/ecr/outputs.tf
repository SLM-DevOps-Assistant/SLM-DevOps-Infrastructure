output "repository_urls" {
  description = "Map of ECR repository name to full registry URL."
  value       = { for k, mod in module.ecr : k => mod.repository_url }
}

