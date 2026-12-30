resource "aws_s3_bucket" "project_alice" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_ownership_controls" "project_alice" {
  bucket = aws_s3_bucket.project_alice.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "project_alice" {
  bucket = aws_s3_bucket.project_alice.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "project_alice" {
  bucket = aws_s3_bucket.project_alice.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "project_alice" {
  bucket = aws_s3_bucket.project_alice.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "project_alice" {
  bucket = aws_s3_bucket.project_alice.id

  rule {
    id     = "versioning_rule"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days           = var.data_retention_days
      newer_noncurrent_versions = var.num_versions_to_keep
    }
  }
}

resource "aws_s3_bucket_policy" "project_alice_oac" {
  bucket = aws_s3_bucket.project_alice.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipalRead"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.project_alice.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.project_alice.arn
          }
        }
      },
      {
        Sid    = "AllowCloudFrontServicePrincipalListFor404"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.project_alice.arn
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.project_alice.arn
          }
        }
      }
    ]
  })
}
