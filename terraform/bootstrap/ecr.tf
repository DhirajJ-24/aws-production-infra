# Private storage for the app's Docker images.
resource "aws_ecr_repository" "app" {
  name = "todo-app"

  # A tag such as "v1" can't be reused for a different image.
  image_tag_mutability = "IMMUTABLE"

  # Lets "terraform destroy" delete the repository even if it has images in it.
  force_delete = true
}

# Keep the newest 5 images and delete older ones automatically.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the newest 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}

# The address we push images to.
output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}
