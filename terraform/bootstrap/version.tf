# The version of the app that EC2 runs. GitHub Actions updates it on each deploy.
resource "aws_ssm_parameter" "app_version" {
  name  = "/todo/app-version"
  type  = "String"
  value = "none" # only a starting value

  # Don't let Terraform undo GitHub's updates.
  lifecycle {
    ignore_changes = [value]
  }
}
