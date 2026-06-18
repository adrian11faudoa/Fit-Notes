################################################################################
# FitForge — ECS Fargate Module
# Service auto-scales 1–10 tasks, pulls secrets from Secrets Manager,
# logs to CloudWatch, rolls back on failed deployments
################################################################################

variable "project"               { type = string }
variable "environment"           { type = string }
variable "aws_region"            { type = string }
variable "aws_account_id"        { type = string }
variable "vpc_id"                { type = string }
variable "private_subnet_ids"    { type = list(string) }
variable "ecs_security_group_id" { type = string }
variable "alb_target_group_arn"  { type = string }
variable "ecr_repository_url"    { type = string }
variable "image_tag"             { type = string }
variable "db_host"               { type = string }
variable "db_secret_arn"         { type = string }
variable "redis_host"            { type = string }
variable "secrets_arns"          { type = list(string) }
variable "s3_bucket"             { type = string }
variable "task_cpu"              { type = number }
variable "task_memory"           { type = number }
variable "desired_count"         { type = number }
variable "min_capacity"          { type = number }
variable "max_capacity"          { type = number }

locals {
  name    = "${var.project}-${var.environment}"
  is_prod = var.environment == "prod"
}

# ── CloudWatch Log Group ──────────────────────────────────────
resource "aws_cloudwatch_log_group" "api" {
  name              = "/ecs/${local.name}-api"
  retention_in_days = local.is_prod ? 90 : 14

  tags = { Name = "${local.name}-api-logs" }
}

# ── IAM: Task Execution Role (ECS pulls image + secrets) ──────
resource "aws_iam_role" "ecs_execution" {
  name = "${local.name}-ecs-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_execution_managed" {
  role       = aws_iam_role.ecs_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ecs_execution_secrets" {
  name = "${local.name}-ecs-secrets-policy"
  role = aws_iam_role.ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "kms:Decrypt"]
      Resource = var.secrets_arns
    }]
  })
}

# ── IAM: Task Role (app permissions at runtime) ───────────────
resource "aws_iam_role" "ecs_task" {
  name = "${local.name}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "ecs_task_s3" {
  name = "${local.name}-ecs-s3-policy"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.s3_bucket}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.s3_bucket}"
      },
      {
        # Allow ECS Exec for debugging in non-prod
        Effect   = "Allow"
        Action   = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel"
        ]
        Resource = "*"
      }
    ]
  })
}

# ── ECS Cluster ───────────────────────────────────────────────
resource "aws_ecs_cluster" "main" {
  name = "${local.name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"  # Detailed metrics in CloudWatch
  }

  tags = { Name = "${local.name}-cluster" }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    base              = 1              # Always keep 1 on FARGATE (reliable)
    weight            = 1
    capacity_provider = "FARGATE"
  }
  default_capacity_provider_strategy {
    base              = 0
    weight            = 4              # Prefer FARGATE_SPOT (up to 70% cheaper)
    capacity_provider = "FARGATE_SPOT"
  }
}

# ── Task Definition ───────────────────────────────────────────
resource "aws_ecs_task_definition" "api" {
  family                   = "${local.name}-api"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = aws_iam_role.ecs_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name      = "api"
      image     = "${var.ecr_repository_url}:${var.image_tag}"
      essential = true

      portMappings = [{
        containerPort = 3000
        protocol      = "tcp"
      }]

      environment = [
        { name = "NODE_ENV",         value = var.environment },
        { name = "PORT",             value = "3000" },
        { name = "DB_HOST",          value = split(":", var.db_host)[0] },
        { name = "DB_PORT",          value = "5432" },
        { name = "DB_NAME",          value = replace("${var.project}${var.environment}", "-", "_") },
        { name = "DB_USER",          value = "${replace(var.project, "-", "_")}_app" },
        { name = "REDIS_HOST",       value = var.redis_host },
        { name = "REDIS_PORT",       value = "6379" },
        { name = "REDIS_TLS",        value = "true" },
        { name = "AWS_REGION",       value = var.aws_region },
        { name = "S3_BUCKET",        value = var.s3_bucket },
        { name = "LOG_LEVEL",        value = local.is_prod ? "warn" : "debug" },
      ]

      # Secrets injected from Secrets Manager at container start
      secrets = [
        { name = "DB_PASS",                   valueFrom = "${var.db_secret_arn}" },
        { name = "REDIS_PASS",                valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/redis-auth" },
        { name = "JWT_SECRET",                valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/jwt-secret" },
        { name = "GOOGLE_CLIENT_ID",          valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:GOOGLE_CLIENT_ID::" },
        { name = "GOOGLE_CLIENT_SECRET",      valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:GOOGLE_CLIENT_SECRET::" },
        { name = "APPLE_CLIENT_ID",           valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:APPLE_CLIENT_ID::" },
        { name = "APPLE_TEAM_ID",             valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:APPLE_TEAM_ID::" },
        { name = "APPLE_KEY_ID",              valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:APPLE_KEY_ID::" },
        { name = "APPLE_PRIVATE_KEY",         valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:APPLE_PRIVATE_KEY::" },
        { name = "REVENUECAT_WEBHOOK_SECRET", valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.project}/${var.environment}/app-secrets:REVENUECAT_WEBHOOK_SECRET::" },
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.api.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "api"
        }
      }

      # Health check at container level
      healthCheck = {
        command     = ["CMD-SHELL", "wget -qO- http://localhost:3000/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      # Stop gracefully
      stopTimeout = 30
    }
  ])

  tags = { Name = "${local.name}-api-task" }
}

# ── ECS Service ───────────────────────────────────────────────
resource "aws_ecs_service" "api" {
  name                               = "${local.name}-api"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.api.arn
  desired_count                      = var.desired_count
  enable_ecs_managed_tags            = true
  enable_execute_command             = !local.is_prod  # ECS Exec for dev/staging debugging
  health_check_grace_period_seconds  = 60
  force_new_deployment               = true

  # Deployment: rolling update, 0 downtime
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true   # Auto-rollback if deployment fails
    rollback = true
  }

  deployment_controller {
    type = "ECS"
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.ecs_security_group_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = var.alb_target_group_arn
    container_name   = "api"
    container_port   = 3000
  }

  # Run DB migrations before traffic routes to new tasks
  # Uses a lifecycle hook via EventBridge + Lambda (see scripts/run-migrations.sh)

  lifecycle {
    # Don't let Terraform reset the task count when autoscaling changes it
    ignore_changes = [desired_count, task_definition]
  }

  tags = { Name = "${local.name}-api-service" }
}

# ── Auto Scaling ──────────────────────────────────────────────
resource "aws_appautoscaling_target" "ecs" {
  max_capacity       = var.max_capacity
  min_capacity       = var.min_capacity
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.api.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Scale on CPU > 60%
resource "aws_appautoscaling_policy" "cpu" {
  name               = "${local.name}-cpu-scaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = 60.0
    scale_in_cooldown  = 300  # Wait 5min before scaling in
    scale_out_cooldown = 60   # Scale out fast
  }
}

# Scale on Memory > 75%
resource "aws_appautoscaling_policy" "memory" {
  name               = "${local.name}-memory-scaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }
    target_value       = 75.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

# ── CloudWatch Alarms ─────────────────────────────────────────
resource "aws_cloudwatch_metric_alarm" "ecs_cpu" {
  alarm_name          = "${local.name}-ecs-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 300
  statistic           = "Average"
  threshold           = 85
  alarm_description   = "ECS CPU > 85% (autoscaling may be lagging)"
  dimensions = {
    ClusterName = aws_ecs_cluster.main.name
    ServiceName = aws_ecs_service.api.name
  }
}

output "cluster_name"  { value = aws_ecs_cluster.main.name }
output "service_name"  { value = aws_ecs_service.api.name }
output "task_role_arn" { value = aws_iam_role.ecs_task.arn }
output "log_group"     { value = aws_cloudwatch_log_group.api.name }
