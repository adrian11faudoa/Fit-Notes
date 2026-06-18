################################################################################
# FitForge — AWS Infrastructure (Terraform)
# Full production stack on AWS
################################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.30"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state — S3 + DynamoDB locking
  # Bootstrap once with: ./scripts/bootstrap-tfstate.sh
  backend "s3" {
    bucket         = "fitforge-tfstate"
    key            = "terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "fitforge-tfstate-lock"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "FitForge"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

################################################################################
# Data Sources
################################################################################

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

################################################################################
# Modules
################################################################################

module "vpc" {
  source = "./modules/vpc"

  project     = var.project
  environment = var.environment
  aws_region  = var.aws_region
  azs         = slice(data.aws_availability_zones.available.names, 0, 3)
}

module "ecr" {
  source = "./modules/ecr"

  project     = var.project
  environment = var.environment
}

module "secrets" {
  source = "./modules/secrets"

  project     = var.project
  environment = var.environment
}

module "s3" {
  source = "./modules/s3"

  project     = var.project
  environment = var.environment
  aws_region  = var.aws_region
}

module "rds" {
  source = "./modules/rds"

  project              = var.project
  environment          = var.environment
  vpc_id               = module.vpc.vpc_id
  private_subnet_ids   = module.vpc.private_subnet_ids
  db_security_group_id = module.vpc.db_security_group_id
  db_password_secret   = module.secrets.db_password_secret_arn
  instance_class       = var.rds_instance_class
  allocated_storage    = var.rds_allocated_storage
}

module "elasticache" {
  source = "./modules/elasticache"

  project                    = var.project
  environment                = var.environment
  vpc_id                     = module.vpc.vpc_id
  private_subnet_ids         = module.vpc.private_subnet_ids
  cache_security_group_id    = module.vpc.cache_security_group_id
  node_type                  = var.elasticache_node_type
}

module "alb" {
  source = "./modules/alb"

  project              = var.project
  environment          = var.environment
  vpc_id               = module.vpc.vpc_id
  public_subnet_ids    = module.vpc.public_subnet_ids
  alb_security_group_id = module.vpc.alb_security_group_id
  certificate_arn      = var.acm_certificate_arn
}

module "ecs" {
  source = "./modules/ecs"

  project                 = var.project
  environment             = var.environment
  aws_region              = var.aws_region
  aws_account_id          = data.aws_caller_identity.current.account_id
  vpc_id                  = module.vpc.vpc_id
  private_subnet_ids      = module.vpc.private_subnet_ids
  ecs_security_group_id   = module.vpc.ecs_security_group_id
  alb_target_group_arn    = module.alb.target_group_arn
  ecr_repository_url      = module.ecr.repository_url
  image_tag               = var.api_image_tag
  db_host                 = module.rds.db_endpoint
  db_secret_arn           = module.secrets.db_password_secret_arn
  redis_host              = module.elasticache.redis_endpoint
  secrets_arns            = module.secrets.all_secret_arns
  s3_bucket               = module.s3.media_bucket_name
  task_cpu                = var.ecs_task_cpu
  task_memory             = var.ecs_task_memory
  desired_count           = var.ecs_desired_count
  min_capacity            = var.ecs_min_capacity
  max_capacity            = var.ecs_max_capacity
}
