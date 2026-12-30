output "s3_bucket_name" {
  description = "Name of the S3 bucket for Project ALICE"
  value       = module.static_site.s3_bucket_name
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket for Project ALICE"
  value       = module.static_site.s3_bucket_arn
}

output "s3_bucket_domain_name" {
  description = "Regional domain name of the S3 bucket"
  value       = module.static_site.s3_bucket_domain_name
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution"
  value       = module.static_site.cloudfront_distribution_id
}

output "cloudfront_domain_name" {
  description = "Domain name of the CloudFront distribution"
  value       = module.static_site.cloudfront_domain_name
}

output "site_url" {
  description = "Public HTTPS URL for Project ALICE"
  value       = "https://${local.fqdn}"
}

output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions OIDC IAM role for deploying Project ALICE"
  value       = module.static_site.github_actions_role_arn
}
