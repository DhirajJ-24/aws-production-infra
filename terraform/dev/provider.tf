terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Store the state in S3. The bucket name is given when running "terraform init",
  # because it contains your AWS account ID and variables aren't allowed here.
  # Prod will use a different file, so nothing done here can touch prod.
  backend "s3" {
    key          = "dev/terraform.tfstate"
    region       = "ap-south-2"
    use_lockfile = true # stops two runs from changing the state at the same time
  }
}

provider "aws" {
  region = "ap-south-2"

  # Added to everything we create, so it's easy to find in the AWS console.
  default_tags {
    tags = {
      Project     = "aws-production-infra"
      Environment = "dev"
    }
  }
}
