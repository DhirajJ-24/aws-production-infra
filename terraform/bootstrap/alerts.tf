# Sends alarm emails. It's in bootstrap so you only confirm your email once.

variable "alert_email" {
  description = "The email address that receives alarms"
  type        = string
}

resource "aws_sns_topic" "alerts" {
  name = "todo-alerts"
}

# AWS emails you a link. Alarms only arrive after you click it.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
