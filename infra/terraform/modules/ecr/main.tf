################################################################################
# FitForge — ECR Module
# Private ECR repository for the API Docker image
################################################################################

variable "project"     { type = string }
variable "environment" { type = string }

resource "aws_ecr_repository" "api" {
  name                 = "${var.project}-${var.environment}-api"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true  # Auto-scan for vulnerabilities
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = { Name = "${var.project}-${var.environment}-api" }
}

# Keep last 10 production images, expire untagged after 7 days
resource "aws_ecr_lifecycle_policy" "api" {
  repository = aws_ecr_repository.api.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 tagged images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v", "sha-"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Remove untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      }
    ]
  })
}

output "repository_url"  { value = aws_ecr_repository.api.repository_url }
output "repository_name" { value = aws_ecr_repository.api.name }
output "registry_id"     { value = aws_ecr_repository.api.registry_id }
