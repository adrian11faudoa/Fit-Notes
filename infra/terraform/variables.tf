################################################################################
# FitForge — Terraform Variables
################################################################################

variable "project" {
  description = "Project name used in resource naming"
  type        = string
  default     = "fitforge"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

# ── API Image ─────────────────────────────────────────────────
variable "api_image_tag" {
  description = "Docker image tag to deploy (git SHA or 'latest')"
  type        = string
  default     = "latest"
}

# ── RDS ──────────────────────────────────────────────────────
variable "rds_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.micro"
}

variable "rds_allocated_storage" {
  description = "RDS storage in GB"
  type        = number
  default     = 20
}

# ── ElastiCache ───────────────────────────────────────────────
variable "elasticache_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.t3.micro"
}

# ── ECS ───────────────────────────────────────────────────────
variable "ecs_task_cpu" {
  description = "ECS task CPU units (256 = 0.25 vCPU)"
  type        = number
  default     = 512
}

variable "ecs_task_memory" {
  description = "ECS task memory in MiB"
  type        = number
  default     = 1024
}

variable "ecs_desired_count" {
  description = "Initial number of ECS tasks"
  type        = number
  default     = 2
}

variable "ecs_min_capacity" {
  description = "Minimum ECS tasks for autoscaling"
  type        = number
  default     = 1
}

variable "ecs_max_capacity" {
  description = "Maximum ECS tasks for autoscaling"
  type        = number
  default     = 10
}

# ── ACM ───────────────────────────────────────────────────────
variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS on the ALB (must be in same region)"
  type        = string
  default     = ""  # Leave empty if no custom domain yet
}
