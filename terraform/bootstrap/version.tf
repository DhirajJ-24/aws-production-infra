# The version of the app each copy runs: /todo/dev/app-version and
# /todo/prod/app-version. GitHub Actions updates them on each deploy.
# Separate, so deploying to dev doesn't change what prod runs.
resource "aws_ssm_parameter" "app_version" {
  for_each = toset(["dev", "prod"])

  name  = "/todo/${each.key}/app-version"
  type  = "String"
  value = "none" # only a starting value

  # Don't let Terraform undo GitHub's updates.
  lifecycle {
    ignore_changes = [value]
  }
}
