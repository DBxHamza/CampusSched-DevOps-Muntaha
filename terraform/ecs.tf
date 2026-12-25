# The same images on ECS Fargate: one task with the database, solver and app. For the demo only:
# set ecs_enabled = false (and apply) to stop paying for it.
variable "ecs_enabled" {
  type    = bool
  default = false
}

variable "supabase_url" {
  type    = string
  default = ""
}

variable "supabase_anon_key" {
  type    = string
  default = ""
}

resource "random_password" "ecs" {
  count   = 2
  length  = 32
  special = false
}

resource "random_id" "ecs_field_key" {
  byte_length = 32
}

locals {
  db_url = "postgresql://campussched:${random_password.ecs[0].result}@localhost:5432/campussched"
  logs = { for c in ["db", "migrate", "solver", "app"] : c => {
    logDriver = "awslogs"
    options   = { awslogs-group = "/ecs/${local.name}", awslogs-create-group = "true", awslogs-region = var.region, awslogs-stream-prefix = c }
  } }
  app_env = [
    { name = "DATABASE_URL", value = local.db_url },
    { name = "DB_SSL", value = "off" },
    { name = "AI_SERVICE_URL", value = "http://localhost:8000" },
    { name = "AI_SERVICE_KEY", value = random_password.ecs[1].result },
    { name = "FIELD_ENCRYPTION_KEY", value = random_id.ecs_field_key.b64_std },
    { name = "NEXT_PUBLIC_SUPABASE_URL", value = var.supabase_url },
    { name = "NEXT_PUBLIC_SUPABASE_ANON_KEY", value = var.supabase_anon_key },
    { name = "EMAIL_DISABLED", value = "1" },
  ]
}

resource "aws_iam_role" "ecs_execution" {
  name = "${local.name}-ecs-execution"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ecs-tasks.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ecs_logs" {
  name = "create-log-group"
  role = aws_iam_role.ecs_execution.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "logs:CreateLogGroup", Resource = "*" }]
  })
}

resource "aws_ecs_cluster" "main" {
  name = local.name
}

resource "aws_ecs_task_definition" "app" {
  family                   = "campussched"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 1024
  memory                   = 3072
  execution_role_arn       = aws_iam_role.ecs_execution.arn

  container_definitions = jsonencode([
    {
      name             = "db"
      image            = "public.ecr.aws/docker/library/postgres:17-alpine"
      logConfiguration = local.logs.db
      environment = [
        { name = "POSTGRES_USER", value = "campussched" },
        { name = "POSTGRES_DB", value = "campussched" },
        { name = "POSTGRES_PASSWORD", value = random_password.ecs[0].result },
      ]
      healthCheck = { command = ["CMD-SHELL", "pg_isready -U campussched"], interval = 10, retries = 10 }
    },
    {
      name             = "migrate"
      image            = "${aws_ecr_repository.image["migrate"].repository_url}:latest"
      essential        = false
      command          = ["sh", "-c", "npx prisma db push && npx prisma db execute --file prisma/constraints.sql"]
      environment      = [{ name = "DATABASE_URL", value = local.db_url }]
      dependsOn        = [{ containerName = "db", condition = "HEALTHY" }]
      logConfiguration = local.logs.migrate
    },
    {
      name             = "solver"
      image            = "${aws_ecr_repository.image["solver"].repository_url}:latest"
      environment      = [{ name = "AI_SERVICE_KEY", value = random_password.ecs[1].result }]
      logConfiguration = local.logs.solver
    },
    {
      name             = "app"
      image            = "${aws_ecr_repository.image["app"].repository_url}:latest"
      portMappings     = [{ containerPort = 3000 }]
      environment      = local.app_env
      dependsOn        = [{ containerName = "migrate", condition = "SUCCESS" }]
      logConfiguration = local.logs.app
    },
  ])
}

resource "aws_security_group" "ecs" {
  name        = "${local.name}-ecs"
  description = "CampusSched ECS task"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "ecs" {
  security_group_id = aws_security_group.ecs.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 3000
  to_port           = 3000
}

resource "aws_vpc_security_group_egress_rule" "ecs" {
  security_group_id = aws_security_group.ecs.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_ecs_service" "app" {
  name            = "campussched"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.ecs_enabled ? 1 : 0
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.public.id]
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }
}
