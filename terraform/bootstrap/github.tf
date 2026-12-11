# Lets GitHub Actions deploy to AWS without storing any AWS keys.

# ---------- Accept IDs issued by GitHub ----------

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ---------- The role GitHub uses ----------

resource "aws_iam_role" "github" {
  name = "todo-github"

  # Only the main branch of your repo can use this role. The numbers are the
  # IDs of your GitHub account and repo, which never change.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:DhirajJ-24@170627916/aws-production-infra@1492327701:ref:refs/heads/main"
        }
      }
    }]
  })
}

# ---------- What GitHub is allowed to do ----------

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
        # Upload images to the todo-app repository.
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
        # Read and change the app version.
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = aws_ssm_parameter.app_version.arn
      },
      {
        # Replace the servers in the todo-app Auto Scaling group.
        Effect   = "Allow"
        Action   = ["autoscaling:StartInstanceRefresh", "autoscaling:CancelInstanceRefresh"]
        Resource = "arn:aws:autoscaling:ap-south-2:${data.aws_caller_identity.current.account_id}:autoScalingGroup:*:autoScalingGroupName/todo-app"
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

# GitHub needs this to find the role.
output "github_role_arn" {
  value = aws_iam_role.github.arn
}
