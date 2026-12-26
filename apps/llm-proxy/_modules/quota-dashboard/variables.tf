variable "name" {
  description = "Base name prefix for CloudFront, OAC, Function, and IAM resources"
  type        = string
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name hosting the quota dashboard static assets"
  type        = string
}

variable "hostname" {
  description = "Public hostname served by CloudFront"
  type        = string
}

variable "origin_hostname" {
  description = "Origin hostname for the Lightsail backend behind CloudFront"
  type        = string
}

variable "route53_hosted_zone_id" {
  description = "Route 53 hosted zone ID for the public CloudFront alias records"
  type        = string
}

variable "acm_certificate_arn" {
  description = "ARN of the us-east-1 ACM certificate covering the public hostname"
  type        = string
}

variable "github_oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC identity provider"
  type        = string
}

variable "github_oidc_subject" {
  description = "Exact GitHub OIDC sub claim permitted to assume the dashboard deploy role"
  type        = string
}

variable "path_prefix" {
  description = "URL path and S3 object key prefix (without leading or trailing slashes) for the dashboard UI"
  type        = string
  default     = "quota"

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9._-]*$", var.path_prefix))
    error_message = "path_prefix must be a single path segment without leading or trailing slashes."
  }
}

variable "noncurrent_version_retention_days" {
  description = "Number of days to retain noncurrent S3 object versions before expiration"
  type        = number
  default     = 90
}

variable "newer_noncurrent_versions_to_keep" {
  description = "Number of newer noncurrent S3 object versions to retain"
  type        = number
  default     = 3
}

variable "allow_dns_overwrite" {
  description = "Whether Route 53 alias records may overwrite existing records during cutover"
  type        = bool
  default     = true
}
