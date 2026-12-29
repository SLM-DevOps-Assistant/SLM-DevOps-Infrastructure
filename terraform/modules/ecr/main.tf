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
        description  = "Keep only the latest ${var.image_retention_count} images to minimize ECR storage usage"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.image_retention_count
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
