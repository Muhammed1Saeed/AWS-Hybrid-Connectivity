########################################################
# S3 Deployment Artifact Bucket - Cyber Shield Bundle
########################################################

resource "aws_s3_bucket" "cybershield_deploy" {
  bucket_prefix = "cybershield-deploy-"
  force_destroy = true

  tags = {
    Name = "cybershield-deployment-bucket"
  }
}

resource "aws_s3_bucket_public_access_block" "cybershield_deploy" {
  bucket                  = aws_s3_bucket.cybershield_deploy.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cybershield_deploy" {
  bucket = aws_s3_bucket.cybershield_deploy.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

locals {
  cybershield_bundle_path = "${path.module}/deployment_app.zip"
  cybershield_bundle_key  = "releases/cyber-shield-app.zip"
}

resource "aws_s3_object" "cybershield_bundle" {
  bucket = aws_s3_bucket.cybershield_deploy.id
  key    = local.cybershield_bundle_key
  source = local.cybershield_bundle_path
  etag   = filemd5(local.cybershield_bundle_path)

  depends_on = [aws_s3_bucket_public_access_block.cybershield_deploy]
}
