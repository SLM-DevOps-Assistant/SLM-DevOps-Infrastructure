# Creates AWS Secrets Manager secret containers (NOT secret values) so real credentials
# are populated out-of-band and never stored in Git or Terraform state.

resource "aws_secretsmanager_secret" "orchestrator" {
  name                    = "${var.secret_prefix}/orchestrator"
  description             = "Application & OAuth secrets for langgraph-orchestrator (${var.environment})"
  recovery_window_in_days = var.recovery_window_in_days
}

resource "aws_secretsmanager_secret" "slm_inference" {
  name                    = "${var.secret_prefix}/slm-inference"
  description             = "Upstream LLM proxy credentials for slm-inference (${var.environment})"
  recovery_window_in_days = var.recovery_window_in_days
}
