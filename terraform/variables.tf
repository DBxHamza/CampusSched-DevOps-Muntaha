variable "region" {
  default = "ap-southeast-1"
}

variable "admin_cidr" {
  description = "Your public IP as x.x.x.x/32; SSH and dashboards are open only to it"
  type        = string
}

variable "public_key_file" {
  default = "~/.ssh/campussched_devops.pub"
}
