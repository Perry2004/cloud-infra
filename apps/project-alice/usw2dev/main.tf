locals {
  fqdn = "${var.subdomain_name}.${data.terraform_remote_state.dns.outputs.domain_name}"
}

module "static_site" {
  source = "../_modules/static-site"

  env_name                 = var.env_name
  bucket_name              = "perryz-${var.project_name}-${var.env_name}"
  hostname                 = local.fqdn
  route53_hosted_zone_id   = data.terraform_remote_state.dns.outputs.domain_hosted_zone_id
  acm_certificate_arn      = data.terraform_remote_state.dns.outputs.wildcard_certificate_arn_us_east_1
  github_oidc_provider_arn = data.terraform_remote_state.iam.outputs.github_oidc_provider_arn
  github_repo              = var.github_repo
  github_branch            = var.github_branch
  iam_role_name            = "${var.project_name}-gha-deploy-${var.env_name}"
  data_retention_days      = var.data_retention_days
  num_versions_to_keep     = var.num_versions_to_keep
}
