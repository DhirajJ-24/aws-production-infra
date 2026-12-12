# The prod copy of the app, for real users.
# Everything it creates is in ../modules/todo.

variable "my_ip" {
  description = "Your home IP address, the only one allowed to open the app"
  type        = string
}

module "todo" {
  source = "../modules/todo"

  env     = "prod"
  servers = 2 # one in each AZ, so the app stays up if one fails
  my_ip   = var.my_ip

  # Different ranges from dev, so the two copies never overlap.
  app_subnets = {
    a = "172.31.52.0/24"
    b = "172.31.53.0/24"
  }
  db_subnets = {
    a = "172.31.54.0/24"
    b = "172.31.55.0/24"
  }
}

# Shown after "terraform apply".

output "app_url" {
  value = module.todo.app_url
}

output "dashboard_url" {
  value = module.todo.dashboard_url
}

output "db_address" {
  value = module.todo.db_address
}
