# The settings the dev and prod folders give this module.

variable "env" {
  description = "The copy's name, \"dev\" or \"prod\". It's added to every name, like todo-dev-db"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env must be \"dev\" or \"prod\"."
  }
}

variable "servers" {
  description = "How many EC2 servers to keep running"
  type        = number
}

variable "aws_region" {
  description = "The AWS region to create everything in"
  type        = string
  default     = "ap-south-2"
}

# In each map below, the letter is the AZ: "a" becomes ap-south-2a.
# Dev and prod must use different ranges.

variable "app_subnets" {
  description = "Private subnets, for the EC2 servers"
  type        = map(string)
}

variable "db_subnets" {
  description = "Private subnets, for the RDS database"
  type        = map(string)
}

variable "my_ip" {
  description = "Your home IP address, the only one allowed to open the app"
  type        = string
}
