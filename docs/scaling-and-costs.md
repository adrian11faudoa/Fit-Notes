# FitForge — AWS Cost & Scaling Guide

## Cost Breakdown by Scale

### Tier 1 — Startup (0–1k MAU) · ~$90/mo

| Service | Config | Cost |
|---|---|---|
| ECS Fargate | 1 task × 0.25 vCPU / 512MB (SPOT) | ~$5 |
| RDS PostgreSQL | db.t3.micro, 20GB gp3, single-AZ | ~$18 |
| ElastiCache Redis | cache.t3.micro, 1 node | ~$13 |
| ALB | 1 ALB, minimal LCUs | ~$16 |
| NAT Gateway | 1 (single-AZ, reduced HA) | ~$32 |
| ECR + S3 + CF | Storage + CDN | ~$5 |
| **Total** | | **~$89/mo** |

**Save money at startup:**
- Use 1 NAT Gateway instead of 3 (-$64/mo)
- `db.t3.micro` with no Multi-AZ
- FARGATE_SPOT for all tasks

### Tier 2 — Growth (1k–10k MAU) · ~$200/mo

| Service | Config | Cost |
|---|---|---|
| ECS Fargate | 2–4 tasks × 0.5 vCPU / 1GB (mixed SPOT/ON-DEMAND) | ~$40 |
| RDS PostgreSQL | db.t3.small, 50GB gp3, Multi-AZ | ~$70 |
| ElastiCache Redis | cache.t3.small, 2 nodes | ~$50 |
| ALB + WAF | With managed rules | ~$30 |
| NAT Gateway | 2 AZs | ~$40 |
| **Total** | | **~$230/mo** |

### Tier 3 — Scale (10k–100k MAU) · ~$800/mo

| Service | Config | Cost |
|---|---|---|
| ECS Fargate | 4–10 tasks × 1 vCPU / 2GB | ~$200 |
| RDS PostgreSQL | db.t3.medium + read replica, 200GB | ~$280 |
| ElastiCache Redis | cache.r6g.large, Multi-AZ | ~$180 |
| ALB + WAF + Shield Standard | | ~$50 |
| NAT Gateways × 3 | | ~$96 |
| **Total** | | **~$806/mo** |

---

## Revenue Projections (Break-even Analysis)

### Assumptions
- 5% free → Pro conversion (industry average: 2–5%)
- Pro Monthly: $4.99/mo
- Pro Yearly: $34.99/yr (~$2.92/mo effective)
- Lifetime: $79.99 one-time
- Ad revenue: ~$0.50 ARPU/month for free users

### MAU → MRR Table

| MAU | Paid Users (5%) | Ad Revenue | Sub Revenue | MRR |
|---|---|---|---|---|
| 1,000 | 50 | $475 | $250 | $725 |
| 5,000 | 250 | $2,375 | $1,250 | $3,625 |
| 10,000 | 500 | $4,750 | $2,500 | $7,250 |
| 50,000 | 2,500 | $23,750 | $12,500 | $36,250 |
| 100,000 | 5,000 | $47,500 | $25,000 | $72,500 |

**Break-even point: ~1,500 MAU** (covers $90/mo AWS costs)

---

## Auto-scaling Configuration

The ECS service scales automatically based on CPU and memory:

```
Min tasks: 2 (prod) / 1 (dev)
Max tasks: 20 (prod) / 2 (dev)
Scale out trigger: CPU > 60% for 60s
Scale in trigger: CPU < 60% for 300s (5min cooldown prevents thrashing)
```

### Manual scaling override

```bash
# Temporarily scale up before a marketing push
aws ecs update-service \
  --cluster fitforge-prod-cluster \
  --service fitforge-prod-api \
  --desired-count 5

# Scale down overnight
aws ecs update-service \
  --cluster fitforge-prod-cluster \
  --service fitforge-prod-api \
  --desired-count 2
```

---

## Database Scaling Path

| Users | RDS Config | Notes |
|---|---|---|
| 0–5k | db.t3.micro | Single-AZ, 20GB |
| 5k–20k | db.t3.small, Multi-AZ | Upgrade storage to 100GB |
| 20k–100k | db.t3.medium + read replica | Point analytics queries to replica |
| 100k+ | db.r6g.large + Aurora | Consider Aurora for autoscaling storage |

### Upgrade RDS with zero downtime (Multi-AZ)

```bash
# Multi-AZ performs failover to standby, <60s downtime
aws rds modify-db-instance \
  --db-instance-identifier fitforge-prod-postgres \
  --db-instance-class db.t3.small \
  --apply-immediately
```

---

## Monitoring Runbook

### High CPU alert fires

```bash
# 1. Check current task count
aws ecs describe-services \
  --cluster fitforge-prod-cluster \
  --services fitforge-prod-api \
  --query 'services[0].{desired:desiredCount,running:runningCount}'

# 2. Check if autoscaling is already responding
aws application-autoscaling describe-scaling-activities \
  --service-namespace ecs \
  --resource-id service/fitforge-prod-cluster/fitforge-prod-api

# 3. If autoscaling is slow, manually scale out
aws ecs update-service --cluster fitforge-prod-cluster \
  --service fitforge-prod-api --desired-count 6

# 4. Check logs for root cause
aws logs tail /ecs/fitforge-prod-api --follow --filter-pattern "ERROR"
```

### 5xx error spike

```bash
# Get recent errors
aws logs insights start-query \
  --log-group-name /ecs/fitforge-prod-api \
  --start-time $(date -d '30 minutes ago' +%s) \
  --end-time $(date +%s) \
  --query-string 'fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc | limit 20'
```

### Database connection exhaustion

```bash
# Check current connections
aws cloudwatch get-metric-statistics \
  --namespace AWS/RDS \
  --metric-name DatabaseConnections \
  --dimensions Name=DBInstanceIdentifier,Value=fitforge-prod-postgres \
  --start-time $(date -d '1 hour ago' -u +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ) \
  --period 60 --statistics Average

# If near limit (200), use RDS Proxy for connection pooling
# Add to Terraform:
# resource "aws_db_proxy" "main" { ... }
```

---

## Disaster Recovery

### RTO (Recovery Time Objective): < 15 minutes
### RPO (Recovery Point Objective): < 5 minutes (automated backups every 5 min via RDS)

### Full restore from backup

```bash
# 1. Restore RDS from latest snapshot
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier fitforge-prod-postgres-restored \
  --db-snapshot-identifier $(aws rds describe-db-snapshots \
    --db-instance-identifier fitforge-prod-postgres \
    --query 'reverse(sort_by(DBSnapshots,&SnapshotCreateTime))[0].DBSnapshotIdentifier' \
    --output text)

# 2. Update ECS task definition with new DB endpoint
# 3. Force new deployment
aws ecs update-service \
  --cluster fitforge-prod-cluster \
  --service fitforge-prod-api \
  --force-new-deployment
```

---

## Security Checklist

- [x] VPC with private subnets — no public RDS/Redis
- [x] Security groups — ECS←ALB only, RDS←ECS only
- [x] All secrets in AWS Secrets Manager (never env files in prod)
- [x] ECR image scanning on push
- [x] JWT tokens — 15min access, 30d refresh, rotated on use
- [x] Bcrypt password hashing (cost factor 12)
- [x] Rate limiting at ALB (WAF), NestJS throttler, and Nginx
- [x] TLS 1.3 enforced on ALB and ElastiCache
- [x] GDPR: soft delete, data export, consent flow
- [x] GitHub OIDC — no long-lived AWS access keys
- [x] CloudTrail enabled for audit logging
- [ ] Enable AWS Shield Advanced for DDoS ($3000/mo — enable at scale)
- [ ] Enable GuardDuty for threat detection
- [ ] Regular dependency updates (Dependabot)
