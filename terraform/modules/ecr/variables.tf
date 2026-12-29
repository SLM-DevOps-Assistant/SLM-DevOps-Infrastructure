variable "repository_names" {
  description = "List of private ECR repository names to create."
  type        = list(string)
}

variable "image_retention_count" {
  description = "Maximum number of images retained per ECR repository."
  type        = number
  default     = 5
}

