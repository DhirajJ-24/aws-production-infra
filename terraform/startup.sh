#!/bin/bash
# Every new EC2 server runs this once, when it first starts.
# Terraform fills in the parts that look like $${this}.

# Stop if any step fails.
set -euo pipefail

# 1. Install Docker.
dnf install -y docker
systemctl enable --now docker

# 2. Find out which version to run, and download its image from ECR.
VERSION=$(aws ssm get-parameter --region "${region}" --name "${app_version_param}" \
  --query Parameter.Value --output text)
IMAGE="${repository_url}:$VERSION"
aws ecr get-login-password --region "${region}" |
  docker login --username AWS --password-stdin "${split("/", repository_url)[0]}"
docker pull "$IMAGE"

# 3. Read the database password.
PASSWORD=$(aws ssm get-parameter --region "${region}" --name "${db_password_param}" \
  --with-decryption --query Parameter.Value --output text)
export DATABASE_URL="postgresql+psycopg://tasks:$PASSWORD@${db_address}:5432/tasks"

# 4. Create or update the database tables.
docker run --rm -e DATABASE_URL "$IMAGE" alembic upgrade head

# 5. Start the app, and send its messages to CloudWatch. Docker restarts it if
# it crashes or the server reboots.
docker run -d --name app --restart always -p 8000:8000 \
  --log-driver awslogs \
  --log-opt awslogs-region="${region}" \
  --log-opt awslogs-group="${log_group}" \
  --log-opt awslogs-stream="$(hostname)" \
  -e DATABASE_URL -e APP_VERSION="$VERSION" "$IMAGE"
