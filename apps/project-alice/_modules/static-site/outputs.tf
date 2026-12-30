output "s3_bucket_name" {
  description = "Name of the S3 bucket for Project ALICE"
  value       = aws_s3_bucket.project_alice.bucket
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket for Project ALICE"
  value       = aws_s3_bucket.project_alice.arn
}

output "s3_bucket_domain_name" {
  description = "Regional domain name of the S3 bucket"
  value       = aws_s3_bucket.project_alice.bucket_regional_domain_name
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution"
  value       = aws_cloudfront_distribution.project_alice.id
}

output "cloudfront_domain_name" {
  description = "Domain name of the CloudFront distribution"
  value       = aws_cloudfront_distribution.project_alice.domain_name
}

output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions OIDC IAM role for deploying Project ALICE"
  value       = aws_iam_role.project_alice_gha_deploy.arn
}
