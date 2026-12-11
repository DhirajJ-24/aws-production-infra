variable "aws_region" {
  description = "The AWS region to create everything in"
  type        = string
  default     = "ap-south-2"
}

# In each map below, the letter is the AZ: "a" becomes ap-south-2a.

variable "app_subnets" {
  description = "Private subnets, for the EC2 server"
  type        = map(string)
  default = {
    a = "172.31.48.0/24"
    b = "172.31.49.0/24"
  }
}

variable "db_subnets" {
  description = "Private subnets, for the RDS database"
  type        = map(string)
  default = {
    a = "172.31.50.0/24"
    b = "172.31.51.0/24"
  }
}

variable "my_ip" {
  description = "Your home IP address, the only one allowed to open the app"
  type        = string
}

variable "app_version" {
  description = "The tag of the Docker image to run"
  type        = string
  default     = "v1"
}
