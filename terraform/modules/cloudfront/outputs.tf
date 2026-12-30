output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (empty when disabled)."
  value       = module.cloudfront.cloudfront_distribution_id
}

output "cloudfront_domain_name" {
  description = "CloudFront HTTPS domain name (empty when disabled)."
  value       = module.cloudfront.cloudfront_distribution_domain_name
}

output "cloudfront_url" {
  description = "Public HTTPS URL fronted by CloudFront (empty when disabled)."
  value       = var.enabled && module.cloudfront.cloudfront_distribution_domain_name != "" ? "https://${module.cloudfront.cloudfront_distribution_domain_name}" : ""
}

