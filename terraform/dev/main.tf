# The dev copy of the app, for testing changes before they reach prod.
# Everything it creates is in ../modules/todo.

variable "my_ip" {
  description = "Your home IP address, the only one allowed to open the app"
  type        = string
}

module "todo" {
  source = "../modules/todo"

  env     = "dev"
  servers = 1
  my_ip   = var.my_ip

  app_subnets = {
    a = "172.31.48.0/24"
    b = "172.31.49.0/24"
  }
  db_subnets = {
    a = "172.31.50.0/24"
    b = "172.31.51.0/24"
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
