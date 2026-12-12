# The load balancer gives the app a web address and shares visitors between the servers.

resource "aws_lb" "main" {
  name               = "todo-${var.env}-alb"
  load_balancer_type = "application"
  subnets            = [for subnet in data.aws_subnet.public : subnet.id]
  security_groups    = [aws_security_group.alb.id]
}

# The target group is the list of servers to send visitors to. Auto Scaling
# adds and removes servers for us.
resource "aws_lb_target_group" "app" {
  name     = "todo-${var.env}-app"
  vpc_id   = data.aws_vpc.default.id
  protocol = "HTTP"
  port     = 8000

  # Call /health every 15 seconds to check that the app is working.
  health_check {
    path              = "/health"
    interval          = 15
    healthy_threshold = 2
  }
}

# The listener waits for visitors on port 80 and forwards them.
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  protocol          = "HTTP"
  port              = 80

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

output "app_url" {
  value = "http://${aws_lb.main.dns_name}"
}
