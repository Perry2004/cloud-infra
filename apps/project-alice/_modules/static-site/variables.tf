variable "env_name" {
  description = "Environment name"
  type        = string
}

variable "bucket_name" {
  description = "Name of the private S3 bucket storing static site assets and trace data"
  type        = string
}

variable "hostname" {
  description = "Public FQDN served by CloudFront and created in Route 53"
  type        = string
}

variable "route53_hosted_zone_id" {
  description = "Route 53 hosted zone ID for the public DNS alias records"
  type        = string
}

variable "acm_certificate_arn" {
  description = "ARN of the us-east-1 ACM certificate covering hostname"
  type        = string
}

variable "github_oidc_provider_arn" {
  description = "ARN of the shared GitHub Actions OIDC identity provider"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository allowed to assume the deploy OIDC role (owner/repo)"
  type        = string
}

variable "github_branch" {
  description = "GitHub branch allowed to assume the deploy OIDC role"
  type        = string
}

variable "iam_role_name" {
  description = "Name of the GitHub Actions OIDC IAM role"
  type        = string
}

variable "data_retention_days" {
  description = "Number of days to retain noncurrent S3 object versions"
  type        = number
  default     = 90
}

variable "num_versions_to_keep" {
  description = "Number of noncurrent S3 object versions to retain"
  type        = number
  default     = 3
}
