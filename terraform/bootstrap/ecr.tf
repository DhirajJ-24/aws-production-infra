# Private storage for the app's Docker images.
resource "aws_ecr_repository" "app" {
  name = "todo-app"

  # A tag such as "v1" can't be reused for a different image.
  image_tag_mutability = "IMMUTABLE"

  # Lets "terraform destroy" delete the repository even if it has images in it.
  force_delete = true
}

# Keep the newest 15 images and delete older ones automatically. Enough that
# a few pushes to dev can't delete the image prod is still running.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the newest 15 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 15
      }
      action = { type = "expire" }
    }]
  })
}

# The address we push images to.
output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}
