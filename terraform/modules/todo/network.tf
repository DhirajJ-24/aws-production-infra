# ---------- Already in AWS: looked up, never changed or deleted ----------

data "aws_vpc" "default" {
  default = true
}

# The default public subnets in AZs a and b, for the load balancer.
data "aws_subnet" "public" {
  for_each = toset(["a", "b"])

  vpc_id            = data.aws_vpc.default.id
  availability_zone = "${var.aws_region}${each.key}"
  default_for_az    = true
}

# ---------- Private subnets ----------
# for_each makes one subnet for each entry in the map.

resource "aws_subnet" "app" {
  for_each = var.app_subnets

  vpc_id            = data.aws_vpc.default.id
  cidr_block        = each.value
  availability_zone = "${var.aws_region}${each.key}"

  tags = { Name = "todo-${var.env}-app-${each.key}" }
}

resource "aws_subnet" "db" {
  for_each = var.db_subnets

  vpc_id            = data.aws_vpc.default.id
  cidr_block        = each.value
  availability_zone = "${var.aws_region}${each.key}"

  tags = { Name = "todo-${var.env}-db-${each.key}" }
}

# ---------- NAT gateway ----------
# Lets EC2 reach the internet, without the internet being able to reach EC2.

# The NAT gateway's public IP address.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = { Name = "todo-${var.env}-nat" }
}

# It sits in a public subnet, because it needs the internet itself.
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_subnet.public["a"].id

  tags = { Name = "todo-${var.env}-nat" }
}

# ---------- Private route tables ----------
# AWS adds the route for traffic inside the VPC to every table automatically.

resource "aws_route_table" "app" {
  vpc_id = data.aws_vpc.default.id

  tags = { Name = "todo-${var.env}-app" }
}

# Traffic to the internet goes out through the NAT gateway.
resource "aws_route" "app_internet" {
  route_table_id         = aws_route_table.app.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

# No internet route here, ever.
resource "aws_route_table" "db" {
  vpc_id = data.aws_vpc.default.id

  tags = { Name = "todo-${var.env}-db" }
}

# ---------- Connect each private subnet to its route table ----------
# Without this, they would use the VPC's main route table, which has an
# internet route.

resource "aws_route_table_association" "app" {
  for_each = aws_subnet.app

  subnet_id      = each.value.id
  route_table_id = aws_route_table.app.id
}

resource "aws_route_table_association" "db" {
  for_each = aws_subnet.db

  subnet_id      = each.value.id
  route_table_id = aws_route_table.db.id
}
