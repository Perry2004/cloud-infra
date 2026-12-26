resource "aws_iam_role" "quota_dashboard_deploy" {
  name = "${var.name}-quota-dashboard-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = var.github_oidc_provider_arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = var.github_oidc_subject
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "quota_dashboard_deploy" {
  name = "quota-dashboard-s3-cloudfront-deploy"
  role = aws_iam_role.quota_dashboard_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowS3ListQuotaPrefix"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = [aws_s3_bucket.quota_dashboard.arn]
        Condition = {
          StringLike = {
            "s3:prefix" = [var.path_prefix, "${var.path_prefix}/*"]
          }
        }
      },
      {
        Sid    = "AllowS3ManageQuotaObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = ["${aws_s3_bucket.quota_dashboard.arn}/${var.path_prefix}/*"]
      },
      {
        Sid    = "AllowCloudFrontInvalidation"
        Effect = "Allow"
        Action = [
          "cloudfront:CreateInvalidation",
          "cloudfront:GetInvalidation"
        ]
        Resource = [aws_cloudfront_distribution.llm_proxy.arn]
      }
    ]
  })
}
