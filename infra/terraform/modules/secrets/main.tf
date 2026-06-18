################################################################################
# FitForge — AWS Secrets Manager Module
# Stores all sensitive config. ECS tasks pull at runtime.
################################################################################

variable "project"     { type = string }
variable "environment" { type = string }

resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#$%^&*()-_=+[]{}|;:,.<>?"
}

resource "random_password" "redis" {
  length  = 32
  special = false  # Redis AUTH doesn't support all special chars
}

resource "random_password" "jwt" {
  length  = 64
  special = false
}

# ── Database Password ─────────────────────────────────────────
resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${var.project}/${var.environment}/db-password"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0
  description             = "RDS PostgreSQL password for FitForge ${var.environment}"
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = random_password.db.result
}

# ── Redis Auth Token ──────────────────────────────────────────
resource "aws_secretsmanager_secret" "redis_auth" {
  name                    = "${var.project}/${var.environment}/redis-auth"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0
  description             = "ElastiCache Redis auth token for FitForge ${var.environment}"
}

resource "aws_secretsmanager_secret_version" "redis_auth" {
  secret_id     = aws_secretsmanager_secret.redis_auth.id
  secret_string = random_password.redis.result
}

# ── JWT Secret ────────────────────────────────────────────────
resource "aws_secretsmanager_secret" "jwt_secret" {
  name                    = "${var.project}/${var.environment}/jwt-secret"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0
}

resource "aws_secretsmanager_secret_version" "jwt_secret" {
  secret_id     = aws_secretsmanager_secret.jwt_secret.id
  secret_string = random_password.jwt.result
}

# ── App Secrets (manually populated after first apply) ────────
# These are placeholders — fill via AWS Console or CLI after deploy:
#   aws secretsmanager put-secret-value \
#     --secret-id fitforge/prod/app-secrets \
#     --secret-string '{"GOOGLE_CLIENT_ID":"...","REVENUECAT_API_KEY":"..."}'

resource "aws_secretsmanager_secret" "app_secrets" {
  name                    = "${var.project}/${var.environment}/app-secrets"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0
  description             = "FitForge app secrets: Google, Apple, RevenueCat, AdMob"
}

resource "aws_secretsmanager_secret_version" "app_secrets" {
  secret_id = aws_secretsmanager_secret.app_secrets.id
  secret_string = jsonencode({
    GOOGLE_CLIENT_ID           = "REPLACE_ME"
    GOOGLE_CLIENT_SECRET       = "REPLACE_ME"
    APPLE_CLIENT_ID            = "REPLACE_ME"
    APPLE_TEAM_ID              = "REPLACE_ME"
    APPLE_KEY_ID               = "REPLACE_ME"
    APPLE_PRIVATE_KEY          = "REPLACE_ME"
    REVENUECAT_WEBHOOK_SECRET  = "REPLACE_ME"
    REVENUECAT_API_KEY         = "REPLACE_ME"
  })

  # Prevent Terraform from overwriting manually updated secrets
  lifecycle {
    ignore_changes = [secret_string]
  }
}

output "db_password_secret_arn"  { value = aws_secretsmanager_secret.db_password.arn }
output "redis_auth_secret_arn"   { value = aws_secretsmanager_secret.redis_auth.arn }
output "jwt_secret_arn"          { value = aws_secretsmanager_secret.jwt_secret.arn }
output "app_secrets_arn"         { value = aws_secretsmanager_secret.app_secrets.arn }
output "all_secret_arns" {
  value = [
    aws_secretsmanager_secret.db_password.arn,
    aws_secretsmanager_secret.redis_auth.arn,
    aws_secretsmanager_secret.jwt_secret.arn,
    aws_secretsmanager_secret.app_secrets.arn,
  ]
}
