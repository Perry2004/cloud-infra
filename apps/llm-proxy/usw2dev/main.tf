locals {
  name        = "${var.project_name}-${var.env_name}"
  fqdn        = "${var.subdomain_name}.${data.terraform_remote_state.dns.outputs.domain_name}"
  origin_fqdn = "${var.origin_subdomain_name}.${data.terraform_remote_state.dns.outputs.domain_name}"
}

import {
  to = module.cli_proxy_api.aws_lightsail_instance.cli_proxy_api
  id = "llm-proxy-usw2dev-1gb"
}

module "cli_proxy_api" {
  source = "../_modules/cli-proxy-api"

  instance_name       = "${local.name}-1gb"
  static_ip_name      = "${local.name}-ipv4"
  availability_zone   = var.availability_zone
  lightsail_blueprint = var.lightsail_blueprint_id
  lightsail_bundle    = var.lightsail_bundle_id
  hostname            = local.origin_fqdn
  route53_hosted_zone = data.terraform_remote_state.dns.outputs.domain_hosted_zone_id
}

module "quota_dashboard" {
  source = "../_modules/quota-dashboard"

  name                     = local.name
  bucket_name              = "perryz-llm-quota-dashboard-${var.env_name}"
  hostname                 = local.fqdn
  origin_hostname          = local.origin_fqdn
  route53_hosted_zone_id   = data.terraform_remote_state.dns.outputs.domain_hosted_zone_id
  acm_certificate_arn      = data.terraform_remote_state.dns.outputs.wildcard_certificate_arn_us_east_1
  github_oidc_provider_arn = data.terraform_remote_state.iam.outputs.github_oidc_provider_arn
  github_oidc_subject      = var.quota_dashboard_github_oidc_subject
}
