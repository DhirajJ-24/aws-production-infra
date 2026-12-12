# Passed back to the dev or prod folder.

output "vpc_id" {
  value = data.aws_vpc.default.id
}

output "public_subnet_ids" {
  value = { for az, subnet in data.aws_subnet.public : az => subnet.id }
}

output "app_subnet_ids" {
  value = { for az, subnet in aws_subnet.app : az => subnet.id }
}

output "db_subnet_ids" {
  value = { for az, subnet in aws_subnet.db : az => subnet.id }
}
