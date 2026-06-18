################################################################################
# FitForge — Terraform monitoring + DNS additions to wire into main.tf
# Add these blocks to infra/terraform/main.tf
################################################################################

# ── Paste these into main.tf after the existing module blocks ──

# module "monitoring" {
#   source = "./modules/monitoring"
#
#   project          = var.project
#   environment      = var.environment
#   aws_region       = var.aws_region
#   ecs_cluster_name = module.ecs.cluster_name
#   ecs_service_name = module.ecs.service_name
#   rds_identifier   = module.rds.db_endpoint
#   cache_group_id   = module.elasticache.redis_endpoint
#   alb_arn_suffix   = module.alb.alb_arn
#   log_group        = module.ecs.log_group
#   alarm_email      = var.alarm_email
# }

# module "dns" {
#   count  = var.domain_name != "" ? 1 : 0
#   source = "./modules/dns"
#
#   project      = var.project
#   environment  = var.environment
#   domain_name  = var.domain_name
#   alb_dns_name = module.alb.alb_dns_name
#   alb_zone_id  = module.alb.alb_zone_id
# }

################################################################################
# Additional variables for main variables.tf
################################################################################

# variable "alarm_email" {
#   description = "Email address for CloudWatch alarm notifications"
#   type        = string
#   default     = ""
# }
#
# variable "domain_name" {
#   description = "Base domain (e.g. 'fitforge.app'). Leave empty to skip Route53 setup."
#   type        = string
#   default     = ""
# }

################################################################################
# ALB module — add zone_id output to modules/alb/main.tf
################################################################################

# Add this to the bottom of modules/alb/main.tf:
# output "alb_zone_id" { value = aws_lb.main.zone_id }

################################################################################
# Complete prod terraform.tfvars with all variables
################################################################################

# prod/terraform.tfvars — complete version:
#
# project     = "fitforge"
# environment = "prod"
# aws_region  = "us-east-1"
#
# # Instance sizing
# rds_instance_class       = "db.t3.medium"
# rds_allocated_storage    = 100
# elasticache_node_type    = "cache.t3.small"
#
# # ECS
# ecs_task_cpu      = 512
# ecs_task_memory   = 1024
# ecs_desired_count = 2
# ecs_min_capacity  = 2
# ecs_max_capacity  = 20
#
# # Deployment
# api_image_tag = "latest"
#
# # Domain & SSL (fill after DNS delegation)
# domain_name         = "fitforge.app"
# acm_certificate_arn = ""   # Filled by dns module after first apply
#
# # Alerting
# alarm_email = "ops@fitforge.app"
