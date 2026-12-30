locals {
  s3_origin_id = "S3-${aws_s3_bucket.project_alice.bucket}"
}

# DNS A and AAAA alias records routing the site hostname to CloudFront
resource "aws_route53_record" "project_alice_alias" {
  zone_id = var.route53_hosted_zone_id
  name    = var.hostname
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.project_alice.domain_name
    zone_id                = aws_cloudfront_distribution.project_alice.hosted_zone_id
    evaluate_target_health = false
  }
}

resource "aws_route53_record" "project_alice_alias_ipv6" {
  zone_id = var.route53_hosted_zone_id
  name    = var.hostname
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.project_alice.domain_name
    zone_id                = aws_cloudfront_distribution.project_alice.hosted_zone_id
    evaluate_target_health = false
  }
}

# Origin Access Control to allow CloudFront to access private S3 bucket
resource "aws_cloudfront_origin_access_control" "project_alice" {
  name                              = "ProjectAliceOAC-${var.env_name}"
  description                       = "Origin Access Control for Project ALICE S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# Short TTL cache policy for index.html and /traces/manifest.json
resource "aws_cloudfront_cache_policy" "short_ttl" {
  name        = "ProjectAlice-ShortTTL-${var.env_name}"
  comment     = "Short TTL cache policy (60s default, 300s max) with Gzip and Brotli"
  min_ttl     = 0
  default_ttl = 60
  max_ttl     = 300

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }

    headers_config {
      header_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

# Long immutable cache policy for /traces/* and /assets/* (respects origin Cache-Control, defaults to 1 year)
resource "aws_cloudfront_cache_policy" "immutable" {
  name        = "ProjectAlice-Immutable-${var.env_name}"
  comment     = "Long immutable cache policy (1 year default, respects origin Cache-Control) with Gzip and Brotli"
  min_ttl     = 0
  default_ttl = 31536000
  max_ttl     = 31536000

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }

    headers_config {
      header_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

resource "aws_cloudfront_distribution" "project_alice" {
  enabled             = true
  is_ipv6_enabled     = true
  http_version        = "http2and3"
  comment             = "Project ALICE static frontend and trace data distribution"
  default_root_object = "index.html"
  aliases             = [var.hostname]

  origin {
    domain_name              = aws_s3_bucket.project_alice.bucket_regional_domain_name
    origin_id                = local.s3_origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.project_alice.id
  }

  # 1. /traces/manifest.json: short TTL (must precede /traces/*)
  ordered_cache_behavior {
    path_pattern           = "/traces/manifest.json"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.short_ttl.id
  }

  # 2. /traces/*: long immutable TTL (real 404s preserved)
  ordered_cache_behavior {
    path_pattern           = "/traces/*"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.immutable.id
  }

  # 3. /assets/*: long immutable TTL (real 404s preserved)
  ordered_cache_behavior {
    path_pattern           = "/assets/*"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.immutable.id
  }

  # Default behavior: index.html and hash-routed static assets with short TTL
  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.short_ttl.id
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
    Name = "ProjectAlice-CloudFront-${var.env_name}"
  }

  lifecycle {
    create_before_destroy = true
  }
}
