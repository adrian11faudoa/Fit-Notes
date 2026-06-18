################################################################################
# FitForge — RDS Module
# PostgreSQL 15, Multi-AZ in prod, automated backups, encryption at rest
################################################################################

variable "project"              { type = string }
variable "environment"          { type = string }
variable "vpc_id"               { type = string }
variable "private_subnet_ids"   { type = list(string) }
variable "db_security_group_id" { type = string }
variable "db_password_secret"   { type = string }
variable "instance_class"       { type = string }
variable "allocated_storage"    { type = number }

locals {
  name       = "${var.project}-${var.environment}"
  is_prod    = var.environment == "prod"
  db_name    = replace("${var.project}${var.environment}", "-", "_")
  db_user    = replace("${var.project}_app", "-", "_")
}

data "aws_secretsmanager_secret_version" "db_password" {
  secret_id = var.db_password_secret
}

# ── Subnet Group ─────────────────────────────────────────────
resource "aws_db_subnet_group" "main" {
  name       = "${local.name}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = { Name = "${local.name}-db-subnet-group" }
}

# ── Parameter Group (PostgreSQL tuning) ───────────────────────
resource "aws_db_parameter_group" "main" {
  name   = "${local.name}-pg15"
  family = "postgres15"

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"  # Log queries > 1s
  }
  parameter {
    name  = "log_connections"
    value = "1"
  }
  parameter {
    name  = "log_disconnections"
    value = "1"
  }
  parameter {
    name  = "shared_preload_libraries"
    value = "pg_stat_statements"
  }
  parameter {
    name  = "pg_stat_statements.track"
    value = "all"
  }
  parameter {
    name  = "max_connections"
    value = "200"
  }

  tags = { Name = "${local.name}-pg15-params" }
}

# ── RDS Instance ─────────────────────────────────────────────
resource "aws_db_instance" "main" {
  identifier = "${local.name}-postgres"

  # Engine
  engine               = "postgres"
  engine_version       = "15.5"
  instance_class       = var.instance_class
  parameter_group_name = aws_db_parameter_group.main.name

  # Storage
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.allocated_storage * 5  # Autoscaling up to 5x
  storage_type          = "gp3"
  storage_encrypted     = true

  # Credentials
  db_name  = local.db_name
  username = local.db_user
  password = data.aws_secretsmanager_secret_version.db_password.secret_string

  # Network
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.db_security_group_id]
  publicly_accessible    = false

  # Availability
  multi_az               = local.is_prod  # Multi-AZ in prod only
  availability_zone      = local.is_prod ? null : "us-east-1a"

  # Backups
  backup_retention_period = local.is_prod ? 30 : 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"
  copy_tags_to_snapshot   = true

  # Snapshots on delete in prod
  skip_final_snapshot       = !local.is_prod
  final_snapshot_identifier = local.is_prod ? "${local.name}-final-snapshot" : null
  deletion_protection       = local.is_prod

  # Performance Insights
  performance_insights_enabled          = true
  performance_insights_retention_period = local.is_prod ? 731 : 7  # 2 years in prod

  # Enhanced monitoring
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn

  # Apply changes immediately in dev, during maintenance window in prod
  apply_immediately = !local.is_prod

  tags = { Name = "${local.name}-postgres" }
}

# ── Read Replica (Prod only, for analytics queries) ──────────
resource "aws_db_instance" "replica" {
  count = local.is_prod ? 1 : 0

  identifier             = "${local.name}-postgres-replica"
  replicate_source_db    = aws_db_instance.main.identifier
  instance_class         = var.instance_class
  publicly_accessible    = false
  vpc_security_group_ids = [var.db_security_group_id]
  storage_encrypted      = true
  skip_final_snapshot    = true

  performance_insights_enabled = true
  monitoring_interval          = 60
  monitoring_role_arn          = aws_iam_role.rds_monitoring.arn

  tags = { Name = "${local.name}-postgres-replica" }
}

# ── IAM Role for Enhanced Monitoring ─────────────────────────
resource "aws_iam_role" "rds_monitoring" {
  name = "${local.name}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ── CloudWatch Alarms ─────────────────────────────────────────
resource "aws_cloudwatch_metric_alarm" "db_cpu" {
  alarm_name          = "${local.name}-rds-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "RDS CPU > 80% for 10 minutes"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.id }
}

resource "aws_cloudwatch_metric_alarm" "db_storage" {
  alarm_name          = "${local.name}-rds-storage-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 5368709120  # 5 GB in bytes
  alarm_description   = "RDS free storage < 5GB"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.id }
}

# ── Outputs ───────────────────────────────────────────────────
output "db_endpoint"  { value = aws_db_instance.main.endpoint }
output "db_name"      { value = aws_db_instance.main.db_name }
output "db_username"  { value = aws_db_instance.main.username }
output "db_port"      { value = aws_db_instance.main.port }
output "replica_endpoint" {
  value = length(aws_db_instance.replica) > 0 ? aws_db_instance.replica[0].endpoint : null
}
