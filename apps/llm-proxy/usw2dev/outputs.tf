output "api_base_url" {
  description = "OpenAI-compatible API base URL"
  value       = "https://${local.fqdn}/v1"
}

output "hostname" {
  description = "Public proxy hostname"
  value       = local.fqdn
}

output "origin_hostname" {
  description = "Origin hostname pointed directly at the Lightsail instance behind CloudFront"
  value       = local.origin_fqdn
}

output "quota_dashboard_url" {
  description = "Public URL for the LLM quota dashboard"
  value       = module.quota_dashboard.dashboard_url
}

output "quota_dashboard_bucket" {
  description = "Name of the S3 bucket hosting the LLM quota dashboard"
  value       = module.quota_dashboard.bucket_name
}

output "quota_dashboard_distribution_id" {
  description = "ID of the CloudFront distribution serving the LLM proxy and quota dashboard"
  value       = module.quota_dashboard.distribution_id
}

output "quota_dashboard_deploy_role_arn" {
  description = "ARN of the GitHub Actions OIDC IAM role for deploying the LLM quota dashboard"
  value       = module.quota_dashboard.deploy_role_arn
}

output "static_ipv4_address" {
  description = "Static public IPv4 address attached to the Lightsail instance"
  value       = module.cli_proxy_api.static_ipv4_address
}

output "ipv6_address" {
  description = "Stable public IPv6 address assigned to the Lightsail instance"
  value       = module.cli_proxy_api.ipv6_address
}

output "ssh_command" {
  description = "SSH command using the Lightsail default regional private key"
  value       = "ssh -i ~/.ssh/LightsailDefaultKey-${var.aws_region}.pem ${module.cli_proxy_api.instance_username}@${module.cli_proxy_api.static_ipv4_address}"
}
