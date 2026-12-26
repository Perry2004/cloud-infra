output "dashboard_url" {
  description = "Public URL for the LLM quota dashboard"
  value       = "https://${var.hostname}/${var.path_prefix}"
}

output "bucket_name" {
  description = "Name of the S3 bucket hosting the LLM quota dashboard"
  value       = aws_s3_bucket.quota_dashboard.bucket
}

output "bucket_arn" {
  description = "ARN of the S3 bucket hosting the LLM quota dashboard"
  value       = aws_s3_bucket.quota_dashboard.arn
}

output "distribution_id" {
  description = "ID of the CloudFront distribution serving the LLM proxy and quota dashboard"
  value       = aws_cloudfront_distribution.llm_proxy.id
}

output "distribution_domain_name" {
  description = "Domain name of the CloudFront distribution"
  value       = aws_cloudfront_distribution.llm_proxy.domain_name
}

output "deploy_role_arn" {
  description = "ARN of the GitHub Actions OIDC IAM role for deploying the LLM quota dashboard"
  value       = aws_iam_role.quota_dashboard_deploy.arn
}
