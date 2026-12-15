locals {
  name = "${var.project_name}-${var.env_name}"
  fqdn = "${var.subdomain_name}.${data.terraform_remote_state.dns.outputs.domain_name}"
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
  hostname            = local.fqdn
  route53_hosted_zone = data.terraform_remote_state.dns.outputs.domain_hosted_zone_id
}
