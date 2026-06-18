################################################################################
# FitForge — S3 + CloudFront Module
# Private media bucket + CloudFront CDN for exercise images/videos
# Pre-signed URLs from the API for secure uploads
################################################################################

variable "project"     { type = string }
variable "environment" { type = string }
variable "aws_region"  { type = string }

locals {
  name    = "${var.project}-${var.environment}"
  is_prod = var.environment == "prod"
}

data "aws_caller_identity" "current" {}

# ── S3 Media Bucket ───────────────────────────────────────────
resource "aws_s3_bucket" "media" {
  bucket        = "${local.name}-media-${data.aws_caller_identity.current.account_id}"
  force_destroy = !local.is_prod

  tags = { Name = "${local.name}-media" }
}

resource "aws_s3_bucket_versioning" "media" {
  bucket = aws_s3_bucket.media.id
  versioning_configuration {
    status = local.is_prod ? "Enabled" : "Suspended"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "media" {
  bucket = aws_s3_bucket.media.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "media" {
  bucket                  = aws_s3_bucket.media.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_cors_configuration" "media" {
  bucket = aws_s3_bucket.media.id
  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST"]
    allowed_origins = ["*"]  # Tighten to your domain in prod
    max_age_seconds = 3600
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "media" {
  bucket = aws_s3_bucket.media.id

  rule {
    id     = "delete-incomplete-multipart"
    status = "Enabled"
    abort_incomplete_multipart_upload { days_after_initiation = 1 }
    filter { prefix = "" }
  }

  rule {
    id     = "move-old-versions-to-ia"
    status = local.is_prod ? "Enabled" : "Disabled"
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
    noncurrent_version_expiration { noncurrent_days = 90 }
    filter { prefix = "" }
  }
}

# ── CloudFront Origin Access Control ─────────────────────────
resource "aws_cloudfront_origin_access_control" "media" {
  name                              = "${local.name}-media-oac"
  description                       = "OAC for FitForge media bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# ── CloudFront Distribution ───────────────────────────────────
resource "aws_cloudfront_distribution" "media" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "FitForge ${var.environment} media CDN"
  default_root_object = ""
  price_class         = local.is_prod ? "PriceClass_All" : "PriceClass_100"

  origin {
    domain_name              = aws_s3_bucket.media.bucket_regional_domain_name
    origin_id                = "S3-${aws_s3_bucket.media.bucket}"
    origin_access_control_id = aws_cloudfront_origin_access_control.media.id
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "S3-${aws_s3_bucket.media.bucket}"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_optimized.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.cors_s3.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.security_headers.arn
    }
  }

  restrictions {
    geo_restriction { restriction_type = "none" }
  }

  viewer_certificate {
    cloudfront_default_certificate = true  # Use custom cert once domain is set up
    minimum_protocol_version       = "TLSv1.2_2021"
  }

  tags = { Name = "${local.name}-media-cdn" }
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_origin_request_policy" "cors_s3" {
  name = "Managed-CORS-S3Origin"
}

# ── CloudFront Function — Security Headers ────────────────────
resource "aws_cloudfront_function" "security_headers" {
  name    = "${local.name}-security-headers"
  runtime = "cloudfront-js-2.0"
  code    = <<-EOF
    async function handler(event) {
      const response = event.response;
      const headers = response.headers;
      headers['strict-transport-security'] = { value: 'max-age=31536000; includeSubDomains' };
      headers['x-content-type-options'] = { value: 'nosniff' };
      headers['x-frame-options'] = { value: 'DENY' };
      headers['x-xss-protection'] = { value: '1; mode=block' };
      headers['referrer-policy'] = { value: 'strict-origin-when-cross-origin' };
      return response;
    }
  EOF
  publish = true
}

# ── S3 Bucket Policy — CloudFront only ───────────────────────
resource "aws_s3_bucket_policy" "media" {
  bucket = aws_s3_bucket.media.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowCloudFrontServicePrincipal"
      Effect = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action   = "s3:GetObject"
      Resource = "${aws_s3_bucket.media.arn}/*"
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = aws_cloudfront_distribution.media.arn
        }
      }
    }]
  })
}

output "media_bucket_name"   { value = aws_s3_bucket.media.bucket }
output "media_bucket_arn"    { value = aws_s3_bucket.media.arn }
output "cloudfront_domain"   { value = aws_cloudfront_distribution.media.domain_name }
output "cloudfront_id"       { value = aws_cloudfront_distribution.media.id }
