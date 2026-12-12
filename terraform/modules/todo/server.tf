# ---------- Created by the bootstrap folder: looked up here ----------

data "aws_ecr_repository" "app" {
  name = "todo-app"
}

# Each copy has its own, so deploying to dev doesn't change what prod runs.
data "aws_ssm_parameter" "app_version" {
  name = "/todo/${var.env}/app-version"
}

# ---------- IAM role: what EC2 is allowed to do ----------

resource "aws_iam_role" "app" {
  name = "todo-${var.env}-app"

  # Only EC2 servers can use this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# Allow downloading Docker images from ECR.
resource "aws_iam_role_policy_attachment" "ecr" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

# Allow reading two settings, and logging in with Session Manager.
resource "aws_iam_role_policy" "ssm" {
  name = "todo-${var.env}-ssm"
  role = aws_iam_role.app.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Read the database password and app version, and no other parameter.
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = [aws_ssm_parameter.db_password.arn, data.aws_ssm_parameter.app_version.arn]
      },
      {
        # The minimum Session Manager needs. These don't support limiting by resource.
        Effect = "Allow"
        Action = [
          "ssm:UpdateInstanceInformation",
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel",
        ]
        Resource = "*"
      },
    ]
  })
}

# Allow saving the app's messages in CloudWatch.
resource "aws_iam_role_policy" "logs" {
  name = "todo-${var.env}-logs"
  role = aws_iam_role.app.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "${aws_cloudwatch_log_group.app.arn}:*"
    }]
  })
}

# EC2 needs the role wrapped in an "instance profile".
resource "aws_iam_instance_profile" "app" {
  name = "todo-${var.env}-app"
  role = aws_iam_role.app.name
}

# ---------- Launch template: how to create a server ----------

# The newest Amazon Linux 2023 for ARM processors.
data "aws_ssm_parameter" "amazon_linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_launch_template" "app" {
  name                   = "todo-${var.env}-app"
  image_id               = data.aws_ssm_parameter.amazon_linux.insecure_value
  instance_type          = "t4g.micro"
  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  # The script each new server runs. The values below fill in its ${...} parts.
  user_data = base64encode(templatefile("${path.module}/startup.sh", {
    region            = var.aws_region
    repository_url    = data.aws_ecr_repository.app.repository_url
    app_version_param = data.aws_ssm_parameter.app_version.name
    db_address        = aws_db_instance.main.address
    db_password_param = aws_ssm_parameter.db_password.name
    log_group         = aws_cloudwatch_log_group.app.name
  }))
}

# ---------- Auto Scaling group: keeps the servers running ----------

resource "aws_autoscaling_group" "app" {
  name                = "todo-${var.env}-app"
  vpc_zone_identifier = [for subnet in aws_subnet.app : subnet.id]
  target_group_arns   = [aws_lb_target_group.app.arn]

  # Spread over both private subnets. With 2 servers, AWS puts one in each AZ.
  desired_capacity = var.servers
  min_size         = var.servers
  max_size         = var.servers * 2 # room for new servers to start before the old ones stop

  # Replace any server that fails the load balancer's health check. New servers
  # get 5 minutes to start first.
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # When the launch template changes, start new servers, then remove the old ones.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
      instance_warmup        = 420 # 7 minutes, because health checks only count after 5
    }
  }

  # The name and project shown on the server in the EC2 console.
  tag {
    key                 = "Name"
    value               = "todo-${var.env}-app"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "aws-production-infra"
    propagate_at_launch = true
  }

  # The startup script needs the internet and its permissions, so create these first.
  depends_on = [
    aws_route.app_internet,
    aws_route_table_association.app,
    aws_iam_role_policy_attachment.ecr,
    aws_iam_role_policy.ssm,
    aws_iam_role_policy.logs,
    aws_vpc_security_group_egress_rule.app_to_anywhere,
    aws_vpc_security_group_ingress_rule.db_from_app,
  ]
}
