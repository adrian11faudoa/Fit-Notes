#!/usr/bin/env bash
# ============================================================
# deploy.sh — Build, push to ECR, deploy to ECS
# Usage:
#   ./infra/scripts/deploy.sh [environment] [aws-region]
#   ./infra/scripts/deploy.sh prod us-east-1
# ============================================================

set -euo pipefail

ENV="${1:-dev}"
REGION="${2:-us-east-1}"
PROJECT="fitforge"
IMAGE_TAG="sha-$(git rev-parse --short HEAD)"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)

echo ""
echo "┌─────────────────────────────────────────────────┐"
echo "│  🏋️  FitForge Deploy                              │"
echo "│  Env: $ENV | Region: $REGION | Tag: $IMAGE_TAG  │"
echo "└─────────────────────────────────────────────────┘"
echo ""

# ── Prerequisites ─────────────────────────────────────────────
command -v aws     >/dev/null 2>&1 || { echo "❌ aws CLI not found"; exit 1; }
command -v docker  >/dev/null 2>&1 || { echo "❌ docker not found"; exit 1; }
command -v terraform >/dev/null 2>&1 || { echo "❌ terraform not found"; exit 1; }

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REPO="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/${PROJECT}-${ENV}-api"
ECS_CLUSTER="${PROJECT}-${ENV}-cluster"
ECS_SERVICE="${PROJECT}-${ENV}-api"

# ── Step 1: Build Docker Image ────────────────────────────────
echo "▶ [1/5] Building Docker image..."
docker build \
  --platform linux/amd64 \
  --target production \
  --tag "${ECR_REPO}:${IMAGE_TAG}" \
  --tag "${ECR_REPO}:latest" \
  --cache-from "${ECR_REPO}:latest" \
  ./backend

echo "✓ Image built: ${IMAGE_TAG}"

# ── Step 2: Push to ECR ───────────────────────────────────────
echo ""
echo "▶ [2/5] Pushing to ECR..."
aws ecr get-login-password --region "$REGION" | \
  docker login --username AWS --password-stdin "${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

docker push "${ECR_REPO}:${IMAGE_TAG}"
docker push "${ECR_REPO}:latest"
echo "✓ Pushed to ECR"

# ── Step 3: Run DB Migrations ─────────────────────────────────
echo ""
echo "▶ [3/5] Running DB migrations..."

# Launch a one-off ECS task for migrations
TASK_SUBNETS=$(aws ecs describe-services \
  --cluster "$ECS_CLUSTER" \
  --services "$ECS_SERVICE" \
  --query 'services[0].networkConfiguration.awsvpcConfiguration.subnets' \
  --output text)

TASK_SG=$(aws ecs describe-services \
  --cluster "$ECS_CLUSTER" \
  --services "$ECS_SERVICE" \
  --query 'services[0].networkConfiguration.awsvpcConfiguration.securityGroups' \
  --output text)

TASK_DEF=$(aws ecs describe-services \
  --cluster "$ECS_CLUSTER" \
  --services "$ECS_SERVICE" \
  --query 'services[0].taskDefinition' \
  --output text)

MIGRATION_TASK=$(aws ecs run-task \
  --cluster "$ECS_CLUSTER" \
  --task-definition "$TASK_DEF" \
  --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[$TASK_SUBNETS],securityGroups=[$TASK_SG],assignPublicIp=DISABLED}" \
  --overrides '{"containerOverrides":[{"name":"api","command":["npm","run","migration:run"]}]}' \
  --query 'tasks[0].taskArn' \
  --output text)

echo "  Migration task: $MIGRATION_TASK"
echo "  Waiting for migrations to complete..."
aws ecs wait tasks-stopped --cluster "$ECS_CLUSTER" --tasks "$MIGRATION_TASK"

EXIT_CODE=$(aws ecs describe-tasks \
  --cluster "$ECS_CLUSTER" \
  --tasks "$MIGRATION_TASK" \
  --query 'tasks[0].containers[0].exitCode' \
  --output text)

if [ "$EXIT_CODE" != "0" ]; then
  echo "❌ Migrations failed (exit code: $EXIT_CODE)"
  echo "  Logs: aws logs tail /ecs/${PROJECT}-${ENV}-api --follow"
  exit 1
fi
echo "✓ Migrations complete"

# ── Step 4: Update ECS Service ────────────────────────────────
echo ""
echo "▶ [4/5] Deploying to ECS..."

# Update task definition with new image
CURRENT_TASK_DEF=$(aws ecs describe-task-definition \
  --task-definition "$TASK_DEF" \
  --query 'taskDefinition' \
  --output json)

NEW_TASK_DEF=$(echo "$CURRENT_TASK_DEF" | python3 -c "
import sys, json
td = json.load(sys.stdin)
for c in td['containerDefinitions']:
    if c['name'] == 'api':
        parts = c['image'].split(':')
        c['image'] = parts[0] + ':${IMAGE_TAG}'
# Remove fields that cause errors on re-registration
for field in ['taskDefinitionArn','revision','status','requiresAttributes',
              'placementConstraints','compatibilities','registeredAt','registeredBy']:
    td.pop(field, None)
print(json.dumps(td))
")

NEW_TASK_DEF_ARN=$(echo "$NEW_TASK_DEF" | \
  aws ecs register-task-definition --cli-input-json /dev/stdin \
  --query 'taskDefinition.taskDefinitionArn' --output text)

echo "  New task def: $NEW_TASK_DEF_ARN"

aws ecs update-service \
  --cluster "$ECS_CLUSTER" \
  --service "$ECS_SERVICE" \
  --task-definition "$NEW_TASK_DEF_ARN" \
  --force-new-deployment \
  --output text > /dev/null

echo "  Waiting for deployment to stabilize..."
aws ecs wait services-stable --cluster "$ECS_CLUSTER" --services "$ECS_SERVICE"
echo "✓ Deployment complete"

# ── Step 5: Health Check ──────────────────────────────────────
echo ""
echo "▶ [5/5] Health check..."
ALB_DNS=$(aws elbv2 describe-load-balancers \
  --names "${PROJECT}-${ENV}-alb" \
  --query 'LoadBalancers[0].DNSName' \
  --output text)

HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://${ALB_DNS}/health" || true)
if [ "$HTTP_STATUS" = "200" ]; then
  echo "✓ Health check passed (HTTP $HTTP_STATUS)"
else
  echo "⚠ Health check returned HTTP $HTTP_STATUS — check CloudWatch logs"
fi

echo ""
echo "┌─────────────────────────────────────────────────┐"
echo "│  ✅ Deploy Complete!                             │"
echo "│  API: http://${ALB_DNS}          │"
echo "│  Tag: ${IMAGE_TAG}                              │"
echo "│  Logs: aws logs tail /ecs/${PROJECT}-${ENV}-api │"
echo "└─────────────────────────────────────────────────┘"
