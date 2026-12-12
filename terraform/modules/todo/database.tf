# ---------- Password ----------
# "ephemeral" and the "_wo" (write-only) settings keep the password out of
# Terraform's state. To change it, increase both "_wo_version" numbers together.

ephemeral "random_password" "db" {
  length  = 32
  special = false # letters and numbers only, so it's safe inside DATABASE_URL
}

# Saved encrypted in Parameter Store, where EC2 will read it.
resource "aws_ssm_parameter" "db_password" {
  name             = "/todo/${var.env}/db-password"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = 1
}

# ---------- Database ----------

# The subnets RDS may use: the two private DB subnets.
resource "aws_db_subnet_group" "main" {
  name       = "todo-${var.env}-db"
  subnet_ids = [for subnet in aws_subnet.db : subnet.id]
}

resource "aws_db_instance" "main" {
  identifier     = "todo-${var.env}-db"
  engine         = "postgres"
  engine_version = "17"
  instance_class = "db.t4g.micro"

  allocated_storage = 15    # GB
  storage_type      = "gp2" # gp3 needs at least 20 GB
  storage_encrypted = true

  db_name             = "tasks"
  username            = "tasks"
  password_wo         = ephemeral.random_password.db.result
  password_wo_version = 1

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false

  # Lets "terraform destroy" delete the database without saving a final backup.
  skip_final_snapshot = true
}

output "db_address" {
  value = aws_db_instance.main.address
}
