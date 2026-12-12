# Lets GitHub Actions deploy to AWS without storing any AWS keys.
# There are two roles: one for dev and one for prod.

# ---------- Accept IDs issued by GitHub ----------

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  # Your GitHub repo. The numbers are the IDs of your GitHub account and repo,
  # which never change.
  github_repo = "repo:DhirajJ-24@170627916/aws-production-infra@1492327701"

  # The address of an Auto Scaling group, without its name.
  asg_arn = "arn:aws:autoscaling:ap-south-2:${data.aws_caller_identity.current.account_id}:autoScalingGroup:*:autoScalingGroupName"
}

# ---------- Dev role: builds images and deploys to dev ----------

resource "aws_iam_role" "github" {
  name = "todo-github"

  # Only these two can use this role: jobs started by a push to the main branch
  # (the build), and jobs in the GitHub "dev" environment (the dev deploy).
  # A list here means "any one of these".
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = [
            "${local.github_repo}:ref:refs/heads/main",
            "${local.github_repo}:environment:dev",
          ]
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "github" {
  name = "todo-deploy"
  role = aws_iam_role.github.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Log in to ECR. This can't be limited to one repository.
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        # Upload images to the todo-app repository. Only this role can.
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:DescribeImages",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = aws_ecr_repository.app.arn
      },
      {
        # Read and change dev's app version.
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = aws_ssm_parameter.app_version["dev"].arn
      },
      {
        # Replace the servers in dev's Auto Scaling group.
        Effect   = "Allow"
        Action   = ["autoscaling:StartInstanceRefresh", "autoscaling:CancelInstanceRefresh"]
        Resource = "${local.asg_arn}/todo-dev-app"
      },
      {
        # Check how a deployment is going. These can't be limited to one group.
        Effect   = "Allow"
        Action   = ["autoscaling:DescribeAutoScalingGroups", "autoscaling:DescribeInstanceRefreshes"]
        Resource = "*"
      },
    ]
  })
}

# ---------- Prod role: deploys to prod after you approve ----------

resource "aws_iam_role" "github_prod" {
  name = "todo-github-prod"

  # Only jobs in the GitHub "production" environment can use this role, and
  # GitHub only starts them after you click Approve.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "${local.github_repo}:environment:production"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "github_prod" {
  name = "todo-deploy-prod"
  role = aws_iam_role.github_prod.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Check that an image is in ECR. It can't upload: prod only runs images
        # that went through dev first.
        Effect   = "Allow"
        Action   = "ecr:DescribeImages"
        Resource = aws_ecr_repository.app.arn
      },
      {
        # Read and change prod's app version.
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = aws_ssm_parameter.app_version["prod"].arn
      },
      {
        # Replace the servers in prod's Auto Scaling group.
        Effect   = "Allow"
        Action   = ["autoscaling:StartInstanceRefresh", "autoscaling:CancelInstanceRefresh"]
        Resource = "${local.asg_arn}/todo-prod-app"
      },
      {
        # Check how a deployment is going. These can't be limited to one group.
        Effect   = "Allow"
        Action   = ["autoscaling:DescribeAutoScalingGroups", "autoscaling:DescribeInstanceRefreshes"]
        Resource = "*"
      },
    ]
  })
}

# GitHub needs these to find the roles.

output "github_role_arn" {
  description = "For the repository secret AWS_ROLE_ARN (dev)"
  value       = aws_iam_role.github.arn
}

output "github_prod_role_arn" {
  description = "For the production environment's secret AWS_PROD_ROLE_ARN"
  value       = aws_iam_role.github_prod.arn
}
