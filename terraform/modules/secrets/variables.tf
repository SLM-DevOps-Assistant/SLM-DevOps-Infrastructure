variable "secret_prefix" {
  description = "Prefix for AWS Secrets Manager secret names (e.g., slm-devops)."
  type        = string
  default     = "slm-devops"
}

variable "environment" {
  description = "Deployment environment label used in secret descriptions."
  type        = string
}

variable "recovery_window_in_days" {
  description = "Days before deleted secrets are permanently purged (0 allows clean teardown/redeploy in dev; use 7-30 in prod)."
  type        = number
  default     = 0

  validation {
    condition     = var.recovery_window_in_days == 0 || (var.recovery_window_in_days >= 7 && var.recovery_window_in_days <= 30)
    error_message = "recovery_window_in_days must be 0 or between 7 and 30."
  }
}
