variable "aws_region" {
  description = "AWS region in which to deploy SillyTavern"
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
  default     = "st-llm"
}

variable "subdomain_name" {
  description = "Subdomain created beneath the shared Route 53 zone"
  type        = string
  default     = "st"
}

variable "lightsail_blueprint_id" {
  description = "Lightsail operating-system blueprint"
  type        = string
  default     = "ubuntu_24_04"

  validation {
    condition     = var.lightsail_blueprint_id == "ubuntu_24_04"
    error_message = "Ubuntu_24_04 is expected."
  }
}

variable "lightsail_bundle_id" {
  type    = string
  default = "micro_3_0" // 1 GB RAM
}
