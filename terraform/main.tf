terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "campussched-muntaha" }
  }
}

locals {
  name = "cs-muntaha"

  servers = {
    app     = { type = "m7i-flex.large", disk = 40, ip = "10.30.1.10" }
    ci      = { type = "m7i-flex.large", disk = 40, ip = "10.30.1.20" }
    monitor = { type = "t3.small", disk = 20, ip = "10.30.1.30" }
  }

  # port => who may connect
  public_ports = { app = [80, 30080], ci = [], monitor = [] }
  admin_ports  = { app = [22], ci = [22, 8080, 9000], monitor = [22, 3000, 9090] }

  admin_rules = merge([for s, ports in local.admin_ports : {
    for p in ports : "${s}-${p}" => { server = s, port = p }
  }]...)
  public_rules = merge([for s, ports in local.public_ports : {
    for p in ports : "${s}-${p}" => { server = s, port = p }
  }]...)
}

# ---------------------------------------------------------------- network
resource "aws_vpc" "main" {
  cidr_block           = "10.30.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "${local.name}-vpc" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

data "aws_ec2_instance_type_offerings" "zones" {
  filter {
    name   = "instance-type"
    values = ["m7i-flex.large"]
  }
  location_type = "availability-zone"
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.30.1.0/24"
  availability_zone       = sort(data.aws_ec2_instance_type_offerings.zones.locations)[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "server" {
  for_each    = local.servers
  name        = "${local.name}-${each.key}"
  description = "CampusSched DevOps ${each.key} server"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "admin" {
  for_each          = local.admin_rules
  security_group_id = aws_security_group.server[each.value.server].id
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  for_each          = local.public_rules
  security_group_id = aws_security_group.server[each.value.server].id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
}

# Servers talk to each other freely inside the VPC (deploys, metric scraping).
resource "aws_vpc_security_group_ingress_rule" "internal" {
  for_each          = local.servers
  security_group_id = aws_security_group.server[each.key].id
  cidr_ipv4         = aws_vpc.main.cidr_block
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each          = local.servers
  security_group_id = aws_security_group.server[each.key].id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------------------------------------------------------------- servers
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "admin" {
  key_name   = local.name
  public_key = file(var.public_key_file)
}

resource "aws_instance" "server" {
  for_each               = local.servers
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = each.value.type
  subnet_id              = aws_subnet.public.id
  private_ip             = each.value.ip
  vpc_security_group_ids = [aws_security_group.server[each.key].id]
  key_name               = aws_key_pair.admin.key_name
  iam_instance_profile   = try(aws_iam_instance_profile.server[each.key].name, null)

  root_block_device {
    volume_size = each.value.disk
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = { Name = "${local.name}-${each.key}" }

  lifecycle {
    ignore_changes = [ami]
  }
}

# Fixed addresses, so links in the report keep working after a stop/start.
resource "aws_eip" "server" {
  for_each = local.servers
  domain   = "vpc"
  instance = aws_instance.server[each.key].id
  tags     = { Name = "${local.name}-${each.key}" }
}

# Ansible inventory, written from what was just created.
resource "local_file" "inventory" {
  filename = "${path.module}/../ansible/inventory.ini"
  content  = <<-EOT
    %{for name, eip in aws_eip.server~}
    [${name}]
    ${eip.public_ip} private_ip=${aws_instance.server[name].private_ip}
    %{endfor~}
  EOT
}

output "public_ips" {
  value = { for name, eip in aws_eip.server : name => eip.public_ip }
}
