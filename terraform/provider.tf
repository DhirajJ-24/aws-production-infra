provider "aws" {
  region = var.aws_region

  # Added to everything we create, so it's easy to find in the AWS console.
  default_tags {
    tags = {
      Project = "aws-production-infra"
    }
  }
}
