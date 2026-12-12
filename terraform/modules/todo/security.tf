# Security groups are firewalls. Anything not allowed here is blocked.
#
#   You --80--> load balancer --8000--> EC2 --5432--> database

# ---------- Load balancer ----------

resource "aws_security_group" "alb" {
  name        = "todo-${var.env}-alb"
  description = "Load balancer"
  vpc_id      = data.aws_vpc.default.id

  tags = { Name = "todo-${var.env}-alb" }
}

# In: only your IP address. "/32" means exactly one address.
resource "aws_vpc_security_group_ingress_rule" "alb_from_me" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "${var.my_ip}/32"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# Out: only to EC2.
resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 8000
  to_port                      = 8000
}

# ---------- EC2 ----------

resource "aws_security_group" "app" {
  name        = "todo-${var.env}-app"
  description = "EC2 server"
  vpc_id      = data.aws_vpc.default.id

  tags = { Name = "todo-${var.env}-app" }
}

# In: only from the load balancer.
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 8000
  to_port                      = 8000
}

# Out: anywhere, so it can download the Docker image and reach the database.
resource "aws_vpc_security_group_egress_rule" "app_to_anywhere" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # all protocols and ports
}

# ---------- Database ----------

resource "aws_security_group" "db" {
  name        = "todo-${var.env}-db"
  description = "RDS database"
  vpc_id      = data.aws_vpc.default.id

  tags = { Name = "todo-${var.env}-db" }
}

# In: only from EC2. There is no "out" rule, so it can't start connections.
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
