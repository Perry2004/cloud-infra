resource "aws_s3_bucket" "quota_dashboard" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_ownership_controls" "quota_dashboard" {
  bucket = aws_s3_bucket.quota_dashboard.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "quota_dashboard" {
  bucket = aws_s3_bucket.quota_dashboard.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "quota_dashboard" {
  bucket = aws_s3_bucket.quota_dashboard.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "quota_dashboard" {
  bucket = aws_s3_bucket.quota_dashboard.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "quota_dashboard" {
  bucket = aws_s3_bucket.quota_dashboard.id

  depends_on = [aws_s3_bucket_versioning.quota_dashboard]

  rule {
    id     = "versioning_rule"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days           = var.noncurrent_version_retention_days
      newer_noncurrent_versions = var.newer_noncurrent_versions_to_keep
    }
  }
}

resource "aws_s3_bucket_policy" "quota_dashboard_oac" {
  bucket = aws_s3_bucket.quota_dashboard.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.quota_dashboard.arn}/${var.path_prefix}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.llm_proxy.arn
          }
        }
      }
    ]
  })
}
