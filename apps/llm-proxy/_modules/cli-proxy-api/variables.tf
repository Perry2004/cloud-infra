variable "instance_name" {
  description = "Name assigned to the Lightsail instance."
  type        = string
}

variable "static_ip_name" {
  description = "Name of the static IPv4 allocation."
  type        = string
}

variable "availability_zone" {
  description = "Lightsail availability zone"
  type        = string
}

variable "lightsail_blueprint" {
  description = "Lightsail operating-system blueprint ID"
  type        = string
}

variable "lightsail_bundle" {
  description = "Lightsail compute bundle ID"
  type        = string
}

variable "hostname" {
  description = "Origin hostname pointed directly at the Lightsail instance"
  type        = string
}

variable "route53_hosted_zone" {
  description = "Route 53 hosted zone ID in which to create the hostname"
  type        = string
}
