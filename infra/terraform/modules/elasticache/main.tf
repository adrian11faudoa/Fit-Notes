################################################################################
# FitForge — ElastiCache Redis Module
# Redis 7.x, cluster mode disabled, TLS + AUTH, multi-AZ
################################################################################

variable "project"                 { type = string }
variable "environment"             { type = string }
variable "vpc_id"                  { type = string }
variable "private_subnet_ids"      { type = list(string) }
variable "cache_security_group_id" { type = string }
variable "node_type"               { type = string }

locals {
  name    = "${var.project}-${var.environment}"
  is_prod = var.environment == "prod"
}

resource "aws_elasticache_subnet_group" "main" {
  name       = "${local.name}-cache-subnet-group"
  subnet_ids = var.private_subnet_ids
  tags       = { Name = "${local.name}-cache-subnet-group" }
}

resource "aws_elasticache_parameter_group" "main" {
  name   = "${local.name}-redis7"
  family = "redis7"

  parameter {
    name  = "maxmemory-policy"
    value = "allkeys-lru"  # Evict least-recently-used keys when memory full
  }
  parameter {
    name  = "activerehashing"
    value = "yes"
  }
}

resource "aws_elasticache_replication_group" "main" {
  replication_group_id = "${local.name}-redis"
  description          = "FitForge ${var.environment} Redis cluster"

  # Engine
  engine               = "redis"
  engine_version       = "7.1"
  node_type            = var.node_type
  parameter_group_name = aws_elasticache_parameter_group.main.name

  # Cluster config
  num_cache_clusters         = local.is_prod ? 2 : 1  # 2 nodes in prod for failover
  automatic_failover_enabled = local.is_prod
  multi_az_enabled           = local.is_prod

  # Network
  subnet_group_name  = aws_elasticache_subnet_group.main.name
  security_group_ids = [var.cache_security_group_id]

  # Security
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true  # TLS
  auth_token                 = data.aws_secretsmanager_secret_version.redis_auth.secret_string
  auth_token_update_strategy = "ROTATE"

  # Maintenance
  maintenance_window       = "sun:05:00-sun:06:00"
  snapshot_window          = "04:00-05:00"
  snapshot_retention_limit = local.is_prod ? 7 : 1

  # Apply immediately in dev
  apply_immediately = !local.is_prod

  tags = { Name = "${local.name}-redis" }
}

data "aws_secretsmanager_secret_version" "redis_auth" {
  secret_id = "${var.project}/${var.environment}/redis-auth"
  depends_on = []  # Secret created by secrets module first
}

# ── CloudWatch Alarms ─────────────────────────────────────────
resource "aws_cloudwatch_metric_alarm" "cache_cpu" {
  alarm_name          = "${local.name}-cache-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ElastiCache"
  period              = 300
  statistic           = "Average"
  threshold           = 75
  alarm_description   = "ElastiCache CPU > 75%"
  dimensions          = { ReplicationGroupId = aws_elasticache_replication_group.main.id }
}

resource "aws_cloudwatch_metric_alarm" "cache_memory" {
  alarm_name          = "${local.name}-cache-memory-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "FreeableMemory"
  namespace           = "AWS/ElastiCache"
  period              = 300
  statistic           = "Average"
  threshold           = 10485760  # 10 MB
  alarm_description   = "ElastiCache freeable memory < 10MB"
  dimensions          = { ReplicationGroupId = aws_elasticache_replication_group.main.id }
}

output "redis_endpoint"      { value = aws_elasticache_replication_group.main.primary_endpoint_address }
output "redis_reader_endpoint" { value = aws_elasticache_replication_group.main.reader_endpoint_address }
output "redis_port"          { value = aws_elasticache_replication_group.main.port }
