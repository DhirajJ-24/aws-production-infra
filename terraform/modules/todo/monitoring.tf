# ---------- Logs: the app's messages ----------

resource "aws_cloudwatch_log_group" "app" {
  name              = "/todo/${var.env}/app"
  retention_in_days = 7
}

# ---------- Alarms: email when something goes wrong ----------

# Created by the bootstrap folder: looked up here.
data "aws_sns_topic" "alerts" {
  name = "todo-alerts"
}

# No healthy server for 5 minutes.
resource "aws_cloudwatch_metric_alarm" "app_down" {
  alarm_name        = "todo-${var.env}-app-down"
  alarm_description = "The ${var.env} app is down: there is no healthy server."

  namespace   = "AWS/ApplicationELB"
  metric_name = "HealthyHostCount"
  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.app.arn_suffix
  }

  statistic           = "Maximum"
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  period              = 60 # seconds
  evaluation_periods  = 5  # 5 x 60 seconds = 5 minutes
  treat_missing_data  = "notBreaching"

  alarm_actions = [data.aws_sns_topic.alerts.arn] # email when it starts
  ok_actions    = [data.aws_sns_topic.alerts.arn] # email when it recovers
}

# 5 or more errors in 5 minutes.
resource "aws_cloudwatch_metric_alarm" "app_errors" {
  alarm_name        = "todo-${var.env}-app-errors"
  alarm_description = "The ${var.env} app is returning errors."

  namespace   = "AWS/ApplicationELB"
  metric_name = "HTTPCode_Target_5XX_Count"
  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
    TargetGroup  = aws_lb_target_group.app.arn_suffix
  }

  statistic           = "Sum"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 5
  period              = 300
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching" # no data means no errors

  alarm_actions = [data.aws_sns_topic.alerts.arn]
  ok_actions    = [data.aws_sns_topic.alerts.arn]
}

# Average CPU of the EC2 servers above 80% for 10 minutes.
resource "aws_cloudwatch_metric_alarm" "server_busy" {
  alarm_name        = "todo-${var.env}-server-busy"
  alarm_description = "The ${var.env} EC2 servers' average CPU is above 80%."

  namespace   = "AWS/EC2"
  metric_name = "CPUUtilization"
  dimensions  = { AutoScalingGroupName = aws_autoscaling_group.app.name }

  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 80
  period              = 300
  evaluation_periods  = 2

  alarm_actions = [data.aws_sns_topic.alerts.arn]
  ok_actions    = [data.aws_sns_topic.alerts.arn]
}

# Database CPU above 80% for 10 minutes.
resource "aws_cloudwatch_metric_alarm" "db_busy" {
  alarm_name        = "todo-${var.env}-db-busy"
  alarm_description = "The ${var.env} database's CPU is above 80%."

  namespace   = "AWS/RDS"
  metric_name = "CPUUtilization"
  dimensions  = { DBInstanceIdentifier = aws_db_instance.main.identifier }

  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 80
  period              = 300
  evaluation_periods  = 2

  alarm_actions = [data.aws_sns_topic.alerts.arn]
  ok_actions    = [data.aws_sns_topic.alerts.arn]
}

# Less than 2 GB of database storage left.
resource "aws_cloudwatch_metric_alarm" "db_storage" {
  alarm_name        = "todo-${var.env}-db-storage"
  alarm_description = "The ${var.env} database has less than 2 GB of free storage."

  namespace   = "AWS/RDS"
  metric_name = "FreeStorageSpace"
  dimensions  = { DBInstanceIdentifier = aws_db_instance.main.identifier }

  statistic           = "Minimum"
  comparison_operator = "LessThanThreshold"
  threshold           = 2 * 1024 * 1024 * 1024 # 2 GB in bytes
  period              = 300
  evaluation_periods  = 1

  alarm_actions = [data.aws_sns_topic.alerts.arn]
  ok_actions    = [data.aws_sns_topic.alerts.arn]
}

# ---------- Dashboard: graphs on one page ----------

locals {
  # Which load balancer, server group and database the graphs are about.
  alb = ["LoadBalancer", aws_lb.main.arn_suffix, "TargetGroup", aws_lb_target_group.app.arn_suffix]
  ec2 = ["AutoScalingGroupName", aws_autoscaling_group.app.name]
  db  = ["DBInstanceIdentifier", aws_db_instance.main.identifier]

  graphs = [
    { title = "Visitor requests", stat = "Sum", metric = concat(["AWS/ApplicationELB", "RequestCount"], local.alb) },
    { title = "App errors", stat = "Sum", metric = concat(["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count"], local.alb) },
    { title = "Response time (seconds)", stat = "Average", metric = concat(["AWS/ApplicationELB", "TargetResponseTime"], local.alb) },
    { title = "Healthy servers", stat = "Maximum", metric = concat(["AWS/ApplicationELB", "HealthyHostCount"], local.alb) },
    { title = "EC2 CPU (%)", stat = "Average", metric = concat(["AWS/EC2", "CPUUtilization"], local.ec2) },
    { title = "Database CPU (%)", stat = "Average", metric = concat(["AWS/RDS", "CPUUtilization"], local.db) },
    { title = "Database connections", stat = "Average", metric = concat(["AWS/RDS", "DatabaseConnections"], local.db) },
    { title = "Database free storage (bytes)", stat = "Minimum", metric = concat(["AWS/RDS", "FreeStorageSpace"], local.db) },
  ]
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "todo-${var.env}"

  # Make one graph for each entry in the list above, four to a row.
  dashboard_body = jsonencode({
    widgets = [for i, graph in local.graphs : {
      type   = "metric"
      x      = (i % 4) * 6
      y      = floor(i / 4) * 6
      width  = 6
      height = 6
      properties = {
        title   = graph.title
        region  = var.aws_region
        stat    = graph.stat
        period  = 300
        metrics = [graph.metric]
      }
    }]
  })
}

output "dashboard_url" {
  value = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards/dashboard/${aws_cloudwatch_dashboard.main.dashboard_name}"
}
