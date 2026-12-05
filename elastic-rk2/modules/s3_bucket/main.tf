# 1. Environment-specific S3 Bucket for Kubernetes Join Artifacts
resource "aws_s3_bucket" "k8s_bootstrap" {
  bucket        = var.s3_bucket_name
  force_destroy = true # Allows 'terraform destroy' to clean up objects automatically

  tags = {
    Name        = var.s3_bucket_name
    Environment = var.env_name
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "k8s_bootstrap" {
  bucket = aws_s3_bucket.k8s_bootstrap.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "k8s_bootstrap" {
  bucket                  = aws_s3_bucket.k8s_bootstrap.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

