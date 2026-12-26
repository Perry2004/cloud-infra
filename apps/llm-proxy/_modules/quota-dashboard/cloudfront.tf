locals {
  lightsail_origin_id = "Lightsail-${var.origin_hostname}"
  s3_origin_id        = "S3-${aws_s3_bucket.quota_dashboard.bucket}"
}

resource "aws_route53_record" "llm_proxy_alias" {
  zone_id         = var.route53_hosted_zone_id
  name            = var.hostname
  type            = "A"
  allow_overwrite = var.allow_dns_overwrite

  alias {
    name                   = aws_cloudfront_distribution.llm_proxy.domain_name
    zone_id                = aws_cloudfront_distribution.llm_proxy.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "llm_proxy_alias_ipv6" {
  zone_id         = var.route53_hosted_zone_id
  name            = var.hostname
  type            = "AAAA"
  allow_overwrite = var.allow_dns_overwrite

  alias {
    name                   = aws_cloudfront_distribution.llm_proxy.domain_name
    zone_id                = aws_cloudfront_distribution.llm_proxy.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_cloudfront_origin_access_control" "quota_dashboard" {
  name                              = "${var.name}-quota-dashboard-oac"
  description                       = "Origin Access Control for LLM quota dashboard S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_function" "quota_dashboard_rewrite" {
  name    = "${var.name}-quota-dashboard-rewrite"
  runtime = "cloudfront-js-2.0"
  comment = "Rewrite /${var.path_prefix} and /${var.path_prefix}/ to /${var.path_prefix}/index.html"
  publish = true
  code    = <<-EOF
    function handler(event) {
      var request = event.request;
      if (request.uri === '/${var.path_prefix}' || request.uri === '/${var.path_prefix}/') {
        request.uri = '/${var.path_prefix}/index.html';
      }
      return request;
    }
  EOF
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer_except_host_header" {
  name = "Managed-AllViewerExceptHostHeader"
}

resource "aws_cloudfront_distribution" "llm_proxy" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "LLM proxy and quota dashboard distribution"
  aliases         = [var.hostname]

  origin {
    domain_name = var.origin_hostname
    origin_id   = local.lightsail_origin_id

    custom_origin_config {
      http_port                = 80
      https_port               = 443
      origin_protocol_policy   = "https-only"
      origin_ssl_protocols     = ["TLSv1.2"]
      origin_read_timeout      = 60
      origin_keepalive_timeout = 60
    }
  }

  origin {
    domain_name              = aws_s3_bucket.quota_dashboard.bucket_regional_domain_name
    origin_id                = local.s3_origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.quota_dashboard.id
  }

  ordered_cache_behavior {
    path_pattern           = "/${var.path_prefix}"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.quota_dashboard_rewrite.arn
    }
  }

  ordered_cache_behavior {
    path_pattern           = "/${var.path_prefix}/*"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.quota_dashboard_rewrite.arn
    }
  }

  default_cache_behavior {
    allowed_methods          = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods           = ["GET", "HEAD"]
    target_origin_id         = local.lightsail_origin_id
    viewer_protocol_policy   = "redirect-to-https"
    compress                 = false
    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host_header.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = var.acm_certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = {
    Name = "${var.name}-cloudfront"
  }
}
