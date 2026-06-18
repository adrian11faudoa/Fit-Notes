# FitForge — AWS Deployment Guide

Complete step-by-step guide to deploy FitForge on AWS using Terraform and ECS Fargate.

---

## Architecture Overview

```
Internet
    │
    ▼
┌─────────────────────────────────────────────────────────────┐
│  AWS (us-east-1)                                            │
│                                                             │
│  ┌──────────┐    ┌──────────────────────────────────────┐  │
│  │CloudFront│    │  Application Load Balancer (public)  │  │
│  │ (media)  │    │  HTTP→HTTPS redirect + WAF            │  │
│  └────┬─────┘    └──────────────┬───────────────────────┘  │
│       │                         │                           │
│  ┌────▼─────┐   ┌───────────────▼──────────────────────┐   │
│  │  S3      │   │  Private Subnets (3 AZs)             │   │
│  │  Media   │   │                                      │   │
│  │  Bucket  │   │  ┌──────────┐  ┌──────────────────┐  │   │
│  └──────────┘   │  │ECS Task 1│  │ECS Task 2        │  │   │
│                 │  │NestJS API│  │NestJS API        │  │   │
│                 │  └────┬─────┘  └──────┬───────────┘  │   │
│                 │       │               │              │   │
│                 │  ┌────▼───────────────▼───────────┐  │   │
│                 │  │  Database Subnets              │  │   │
│                 │  │  RDS PostgreSQL 15 (Multi-AZ)  │  │   │
│                 │  │  ElastiCache Redis 7           │  │   │
│                 │  └────────────────────────────────┘  │   │
│                 └──────────────────────────────────────┘   │
│                                                             │
│  ┌─────────────┐  ┌──────────────┐  ┌──────────────────┐   │
│  │    ECR      │  │  Secrets     │  │   CloudWatch     │   │
│  │ (Docker     │  │  Manager     │  │   Logs/Metrics   │   │
│  │  images)    │  │  (all creds) │  │   Alarms         │   │
│  └─────────────┘  └──────────────┘  └──────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

---

## Prerequisites

Install these tools locally:

```bash
# AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip && sudo ./aws/install

# Terraform >= 1.6
brew install hashicorp/tap/terraform  # macOS
# or: https://developer.hashicorp.com/terraform/install

# Docker
# https://docs.docker.com/get-docker/

# Configure AWS CLI
aws configure
# Enter: Access Key ID, Secret Key, Region (us-east-1), Output (json)
```

---

## Step 1 — AWS Account Setup

### 1a. Create IAM User for CI/CD (OIDC, preferred)

```bash
# We use GitHub OIDC — no long-lived keys needed
# Create the trust policy for GitHub Actions
cat > github-oidc-trust.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {
      "Federated": "arn:aws:iam::YOUR_ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"
    },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
      },
      "StringLike": {
        "token.actions.githubusercontent.com:sub": "repo:YOUR_GITHUB_ORG/fitforge:*"
      }
    }
  }]
}
EOF

# Create the OIDC provider (one-time per account)
aws iam create-openid-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1

# Create the CI/CD role
aws iam create-role \
  --role-name fitforge-github-actions \
  --assume-role-policy-document file://github-oidc-trust.json

aws iam attach-role-policy \
  --role-name fitforge-github-actions \
  --policy-arn arn:aws:iam::aws:policy/PowerUserAccess  # Tighten in prod
```

### 1b. Set GitHub Secrets

In your GitHub repo → Settings → Secrets → Actions:

```
AWS_ROLE_ARN          = arn:aws:iam::YOUR_ACCOUNT_ID:role/fitforge-github-actions
AWS_ROLE_PROD_ARN     = arn:aws:iam::YOUR_ACCOUNT_ID:role/fitforge-github-actions-prod
REVENUECAT_API_KEY_ANDROID = sk_live_...
PROD_API_URL          = https://api.yourdomain.com  (or ALB DNS after deploy)
SLACK_WEBHOOK_URL     = https://hooks.slack.com/...  (optional)
```

---

## Step 2 — Bootstrap Terraform State

This creates the S3 bucket + DynamoDB table that Terraform uses to store state.

```bash
cd fitforge/infra/scripts
chmod +x bootstrap-tfstate.sh
./bootstrap-tfstate.sh

# Output will give you the bucket name — update main.tf backend block:
# bucket = "fitforge-tfstate-YOUR_ACCOUNT_ID"
```

---

## Step 3 — First Terraform Apply

```bash
cd fitforge/infra/terraform

# Initialize (downloads providers, configures backend)
terraform init

# Preview what will be created (~50 resources)
terraform plan -var-file=environments/dev/terraform.tfvars

# Apply dev environment
terraform apply -var-file=environments/dev/terraform.tfvars

# Save the outputs — you'll need them
terraform output
```

**First apply takes ~15 minutes** (RDS, ElastiCache, VPC endpoints are slow to provision).

---

## Step 4 — Fill in App Secrets

The Terraform run creates placeholder secrets. Fill in the real values:

```bash
# Get the secret ARN
SECRET_ARN=$(aws secretsmanager list-secrets \
  --query "SecretList[?Name=='fitforge/dev/app-secrets'].ARN" \
  --output text)

# Update with real values (fill ALL fields)
aws secretsmanager put-secret-value \
  --secret-id "$SECRET_ARN" \
  --secret-string '{
    "GOOGLE_CLIENT_ID": "YOUR_GOOGLE_CLIENT_ID.apps.googleusercontent.com",
    "GOOGLE_CLIENT_SECRET": "YOUR_GOOGLE_CLIENT_SECRET",
    "APPLE_CLIENT_ID": "com.yourcompany.fitforge",
    "APPLE_TEAM_ID": "YOUR_APPLE_TEAM_ID",
    "APPLE_KEY_ID": "YOUR_APPLE_KEY_ID",
    "APPLE_PRIVATE_KEY": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----",
    "REVENUECAT_WEBHOOK_SECRET": "YOUR_REVENUECAT_WEBHOOK_SECRET",
    "REVENUECAT_API_KEY": "sk_live_..."
  }'
```

---

## Step 5 — Build and Push First Docker Image

```bash
# Get your ECR URL from Terraform output
ECR_URL=$(cd infra/terraform && terraform output -raw ecr_repository_url)
REGION="us-east-1"

# Login to ECR
aws ecr get-login-password --region $REGION | \
  docker login --username AWS --password-stdin $ECR_URL

# Build and push
cd backend
docker build --platform linux/amd64 --target production -t $ECR_URL:latest .
docker push $ECR_URL:latest

echo "Image pushed: $ECR_URL:latest"
```

---

## Step 6 — Force ECS Deployment

```bash
# Get cluster/service names from Terraform
CLUSTER=$(cd infra/terraform && terraform output -raw ecs_cluster_name)
SERVICE=$(cd infra/terraform && terraform output -raw ecs_service_name)

# Run DB migrations first
cd infra/scripts
./deploy.sh dev us-east-1
```

---

## Step 7 — Verify Deployment

```bash
# Get your ALB DNS name
ALB_DNS=$(cd infra/terraform && terraform output -raw api_url)

# Health check
curl http://$ALB_DNS/v1/health

# Expected response:
# {"status":"ok","info":{"database":{"status":"up"},"redis":{"status":"up"}}}

# Swagger UI (dev/staging only)
open http://$ALB_DNS/api
```

---

## Step 8 — Update Flutter App Config

Update `flutter_app/lib/core/config/env.dart`:

```dart
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://YOUR_ALB_DNS/v1',  // ← paste ALB DNS here
  );

  static const String cdnBaseUrl = String.fromEnvironment(
    'CDN_BASE_URL',
    defaultValue: 'https://YOUR_CLOUDFRONT_DOMAIN',  // ← from terraform output cloudfront_url
  );
}
```

---

## Deploy Production

```bash
# 1. Apply prod Terraform
terraform apply -var-file=environments/prod/terraform.tfvars

# 2. Or just push to main branch — GitHub Actions handles it
git push origin main
# GitHub will: test → build → push ECR → request approval → deploy
```

---

## Monitoring & Observability

### CloudWatch Dashboards

```bash
# View live ECS logs
aws logs tail /ecs/fitforge-prod-api --follow

# View last 100 error lines
aws logs filter-log-events \
  --log-group-name /ecs/fitforge-prod-api \
  --filter-pattern "ERROR" \
  --start-time $(date -d '1 hour ago' +%s000)
```

### Alarms Created Automatically

| Alarm | Threshold | Action |
|---|---|---|
| ECS CPU High | > 85% | Alert |
| RDS CPU High | > 80% | Alert |
| RDS Storage Low | < 5GB | Alert |
| ElastiCache CPU | > 75% | Alert |
| ElastiCache Memory | < 10MB | Alert |

### ECS Exec (debug running container)

```bash
# Only available in dev/staging (disabled in prod)
TASK_ARN=$(aws ecs list-tasks \
  --cluster fitforge-dev-cluster \
  --service-name fitforge-dev-api \
  --query 'taskArns[0]' --output text)

aws ecs execute-command \
  --cluster fitforge-dev-cluster \
  --task $TASK_ARN \
  --container api \
  --interactive \
  --command "/bin/sh"
```

---

## Estimated Monthly AWS Costs

### Dev Environment
| Service | Spec | Cost/mo |
|---|---|---|
| ECS Fargate | 1 × 0.25vCPU/512MB (mostly SPOT) | ~$5 |
| RDS PostgreSQL | db.t3.micro, 20GB | ~$18 |
| ElastiCache Redis | cache.t3.micro | ~$13 |
| ALB | 1 ALB, low traffic | ~$16 |
| NAT Gateway | 3 AZs (reduce to 1 in dev) | ~$32 |
| ECR | Storage + transfer | ~$2 |
| **Total** | | **~$86/mo** |

### Production (moderate traffic)
| Service | Spec | Cost/mo |
|---|---|---|
| ECS Fargate | 2-5 × 0.5vCPU/1GB (mixed FARGATE+SPOT) | ~$30-80 |
| RDS PostgreSQL | db.t3.medium, Multi-AZ, 100GB | ~$120 |
| ElastiCache Redis | cache.t3.small, 2 nodes | ~$50 |
| ALB | 1 ALB + WAF | ~$20 |
| NAT Gateway | 3 AZs | ~$32 |
| CloudFront | 10GB/mo transfer | ~$1 |
| **Total** | | **~$253-303/mo** |

> **Cost tip**: Use `cache.t3.micro` + `db.t3.micro` in dev. Single NAT gateway in dev saves ~$65/mo.

---

## Teardown

```bash
# Destroy dev environment (⚠️ deletes everything including RDS data)
cd infra/terraform
terraform destroy -var-file=environments/dev/terraform.tfvars

# Or just stop ECS tasks to save cost temporarily
aws ecs update-service \
  --cluster fitforge-dev-cluster \
  --service fitforge-dev-api \
  --desired-count 0
```
