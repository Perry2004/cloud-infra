variable "aws_region" {
  description = "AWS region in which to deploy Project ALICE"
  type        = string
  default     = "us-west-2"
}

variable "env_name" {
  description = "Environment name"
  type        = string
  default     = "usw2dev"
}

variable "project_name" {
  description = "Project name used for AWS tags and resource names"
  type        = string
  default     = "project-alice"
}

variable "subdomain_name" {
  description = "Subdomain created beneath the shared Route 53 zone"
  type        = string
  default     = "alice"
}

variable "github_repo" {
  description = "GitHub repository identifier allowed to assume the deploy OIDC role (owner/repo or immutable owner@owner_id/repo@repo_id)"
  type        = string
  default     = "Perry2004@69716263/project-alice@1503902366"
}

variable "github_branch" {
  description = "GitHub branch allowed to assume the deploy OIDC role"
  type        = string
  default     = "main"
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
