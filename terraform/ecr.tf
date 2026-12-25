# Container registry, and the server roles that may use it (no access keys on any server).
resource "aws_ecr_repository" "image" {
  for_each     = toset(["app", "solver", "migrate"])
  name         = "campussched/${each.key}"
  force_delete = true
}

locals {
  registry_policy = {
    app = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
    ci  = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
  }
}

resource "aws_iam_role" "server" {
  for_each = local.registry_policy
  name     = "${local.name}-${each.key}"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "registry" {
  for_each   = local.registry_policy
  role       = aws_iam_role.server[each.key].name
  policy_arn = each.value
}

resource "aws_iam_instance_profile" "server" {
  for_each = local.registry_policy
  name     = "${local.name}-${each.key}"
  role     = aws_iam_role.server[each.key].name
}

output "registry" {
  value = split("/", aws_ecr_repository.image["app"].repository_url)[0]
}
