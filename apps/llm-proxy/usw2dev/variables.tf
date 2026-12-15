variable "aws_region" {
  description = "AWS region in which to deploy the proxy"
  type        = string
  default     = "us-west-2"
}

variable "availability_zone" {
  description = "Lightsail availability zone"
  type        = string
  default     = "us-west-2a"
}

variable "env_name" {
  description = "Environment name"
  type        = string
  default     = "usw2dev"
}

variable "project_name" {
  description = "Project name used for AWS tags and resource names"
  type        = string
  default     = "llm-proxy"
}

variable "subdomain_name" {
  description = "Subdomain created beneath the shared Route 53 zone"
  type        = string
  default     = "llm"
}

variable "lightsail_blueprint_id" {
  description = "Lightsail operating-system blueprint"
  type        = string
  default     = "ubuntu_24_04"
}

variable "lightsail_bundle_id" {
  description = "Lightsail compute bundle"
  type        = string
  default     = "micro_3_0"

  validation {
    condition     = contains(["nano_3_0", "micro_3_0"], var.lightsail_bundle_id)
    error_message = "lightsail_bundle_id must be nano_3_0 or micro_3_0."
  }
}
