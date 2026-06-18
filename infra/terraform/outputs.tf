################################################################################
# FitForge — Terraform Outputs
################################################################################

output "api_url" {
  description = "Public URL of the API (ALB DNS or custom domain)"
  value       = module.alb.alb_dns_name
}

output "ecr_repository_url" {
  description = "ECR repository URL for pushing Docker images"
  value       = module.ecr.repository_url
}

output "rds_endpoint" {
  description = "RDS PostgreSQL endpoint (private)"
  value       = module.rds.db_endpoint
  sensitive   = true
}

output "redis_endpoint" {
  description = "ElastiCache Redis endpoint (private)"
  value       = module.elasticache.redis_endpoint
  sensitive   = true
}

output "media_bucket_name" {
  description = "S3 bucket for exercise media"
  value       = module.s3.media_bucket_name
}

output "cloudfront_url" {
  description = "CloudFront distribution URL for media"
  value       = module.s3.cloudfront_domain
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = module.ecs.cluster_name
}

output "ecs_service_name" {
  description = "ECS service name"
  value       = module.ecs.service_name
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}
