output "orchestrator_secret_name" {
  description = "AWS Secrets Manager name for langgraph-orchestrator secrets."
  value       = aws_secretsmanager_secret.orchestrator.name
}

output "orchestrator_secret_arn" {
  description = "AWS Secrets Manager ARN for langgraph-orchestrator secrets."
  value       = aws_secretsmanager_secret.orchestrator.arn
}

output "slm_inference_secret_name" {
  description = "AWS Secrets Manager name for slm-inference secrets."
  value       = aws_secretsmanager_secret.slm_inference.name
}

output "slm_inference_secret_arn" {
  description = "AWS Secrets Manager ARN for slm-inference secrets."
  value       = aws_secretsmanager_secret.slm_inference.arn
}

output "secret_arns" {
  description = "List of all AWS Secrets Manager ARNs granted to External Secrets Operator via IRSA."
  value = [
    aws_secretsmanager_secret.orchestrator.arn,
    aws_secretsmanager_secret.slm_inference.arn,
  ]
}
