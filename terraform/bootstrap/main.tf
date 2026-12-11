# Run this once. It creates the S3 bucket that stores Terraform's state.
# This folder's own state stays on your Mac.

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-2"
}

# Your AWS account ID. Bucket names must be unique across AWS, so we add it to the name.
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "state" {
  bucket = "aws-production-infra-tfstate-${data.aws_caller_identity.current.account_id}"

  # Stops "terraform destroy" from deleting the state by accident.
  lifecycle {
    prevent_destroy = true
  }
}

# Keep old copies of the state, so we can go back to one.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# State can contain secrets, so never allow public access.
resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "bucket_name" {
  value = aws_s3_bucket.state.bucket
}
