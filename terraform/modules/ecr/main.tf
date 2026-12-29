module "ecr" {
  source   = "terraform-aws-modules/ecr/aws"
  version  = "~> 2.3"
  for_each = toset(var.repository_names)

  repository_name                 = each.value
  repository_image_tag_mutability = "MUTABLE"
  repository_image_scan_on_push   = true
  repository_force_delete         = true

  repository_lifecycle_policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep only the latest 5 images to minimize ECR storage usage"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 5
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

variable "repository_names" {
  description = "List of private ECR repository names to create."
  type        = list(string)
}

output "repository_urls" {
  description = "Map of ECR repository name to full registry URL."
  value       = { for k, mod in module.ecr : k => mod.repository_url }
}

