################################################################################
# FitForge — CloudWatch Observability Module
# Dashboard + Alarms + Log Insights queries
################################################################################

variable "project"          { type = string }
variable "environment"      { type = string }
variable "aws_region"       { type = string }
variable "ecs_cluster_name" { type = string }
variable "ecs_service_name" { type = string }
variable "rds_identifier"   { type = string }
variable "cache_group_id"   { type = string }
variable "alb_arn_suffix"   { type = string }
variable "log_group"        { type = string }
variable "alarm_email"      { type = string default = "" }

locals {
  name = "${var.project}-${var.environment}"
}

# ── SNS Topic for alarms ──────────────────────────────────────
resource "aws_sns_topic" "alarms" {
  name = "${local.name}-alarms"
  tags = { Name = "${local.name}-alarms" }
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alarm_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

# ── CloudWatch Dashboard ──────────────────────────────────────
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${local.name}-overview"

  dashboard_body = jsonencode({
    widgets = [
      # ECS CPU
      {
        type   = "metric"
        x      = 0; y = 0; width = 8; height = 6
        properties = {
          title  = "API — CPU Utilization"
          region = var.aws_region
          metrics = [[
            "AWS/ECS", "CPUUtilization",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { stat = "Average", period = 60, color = "#7c5cfc" }
          ]]
          yAxis = { left = { min = 0, max = 100 } }
          annotations = { horizontal = [{ value = 80, color = "#ff4757", label = "Alert" }] }
        }
      },
      # ECS Memory
      {
        type   = "metric"
        x      = 8; y = 0; width = 8; height = 6
        properties = {
          title  = "API — Memory Utilization"
          region = var.aws_region
          metrics = [[
            "AWS/ECS", "MemoryUtilization",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { stat = "Average", period = 60, color = "#39d98a" }
          ]]
          yAxis = { left = { min = 0, max = 100 } }
        }
      },
      # ECS Task Count
      {
        type   = "metric"
        x      = 16; y = 0; width = 8; height = 6
        properties = {
          title  = "API — Running Tasks"
          region = var.aws_region
          metrics = [[
            "ECS/ContainerInsights", "RunningTaskCount",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { stat = "Average", period = 60, color = "#e8ff47" }
          ]]
        }
      },
      # ALB Request Count
      {
        type   = "metric"
        x      = 0; y = 6; width = 8; height = 6
        properties = {
          title  = "ALB — Request Count"
          region = var.aws_region
          metrics = [[
            "AWS/ApplicationELB", "RequestCount",
            "LoadBalancer", var.alb_arn_suffix,
            { stat = "Sum", period = 60, color = "#7c5cfc" }
          ]]
        }
      },
      # ALB 5xx Errors
      {
        type   = "metric"
        x      = 8; y = 6; width = 8; height = 6
        properties = {
          title  = "ALB — 5xx Errors"
          region = var.aws_region
          metrics = [
            [
              "AWS/ApplicationELB", "HTTPCode_Target_5XX_Count",
              "LoadBalancer", var.alb_arn_suffix,
              { stat = "Sum", period = 60, color = "#ff4757", label = "5xx" }
            ],
            [
              "AWS/ApplicationELB", "HTTPCode_Target_4XX_Count",
              "LoadBalancer", var.alb_arn_suffix,
              { stat = "Sum", period = 60, color = "#ff9f43", label = "4xx" }
            ]
          ]
        }
      },
      # ALB Response Time
      {
        type   = "metric"
        x      = 16; y = 6; width = 8; height = 6
        properties = {
          title  = "ALB — Response Time (p99)"
          region = var.aws_region
          metrics = [[
            "AWS/ApplicationELB", "TargetResponseTime",
            "LoadBalancer", var.alb_arn_suffix,
            { stat = "p99", period = 60, color = "#ff9f43" }
          ]]
          annotations = {
            horizontal = [{ value = 1, color = "#ff4757", label = "1s SLA" }]
          }
        }
      },
      # RDS CPU
      {
        type   = "metric"
        x      = 0; y = 12; width = 8; height = 6
        properties = {
          title  = "RDS — CPU"
          region = var.aws_region
          metrics = [[
            "AWS/RDS", "CPUUtilization",
            "DBInstanceIdentifier", var.rds_identifier,
            { stat = "Average", period = 60, color = "#39d98a" }
          ]]
        }
      },
      # RDS Connections
      {
        type   = "metric"
        x      = 8; y = 12; width = 8; height = 6
        properties = {
          title  = "RDS — DB Connections"
          region = var.aws_region
          metrics = [[
            "AWS/RDS", "DatabaseConnections",
            "DBInstanceIdentifier", var.rds_identifier,
            { stat = "Average", period = 60, color = "#7c5cfc" }
          ]]
          annotations = {
            horizontal = [{ value = 150, color = "#ff4757", label = "Max 200" }]
          }
        }
      },
      # Redis CPU
      {
        type   = "metric"
        x      = 16; y = 12; width = 8; height = 6
        properties = {
          title  = "ElastiCache — CPU"
          region = var.aws_region
          metrics = [[
            "AWS/ElastiCache", "CPUUtilization",
            "ReplicationGroupId", var.cache_group_id,
            { stat = "Average", period = 60, color = "#ff9f43" }
          ]]
        }
      },
      # Log Errors (Log Insights widget)
      {
        type = "log"
        x    = 0; y = 18; width = 24; height = 6
        properties = {
          title   = "API Error Logs (last 1 hour)"
          region  = var.aws_region
          query   = "SOURCE '${var.log_group}' | fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc | limit 50"
          view    = "table"
        }
      }
    ]
  })
}

# ── Alarms ────────────────────────────────────────────────────

resource "aws_cloudwatch_metric_alarm" "api_5xx_high" {
  alarm_name          = "${local.name}-api-5xx-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "More than 10 API 5xx errors per minute"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
  treat_missing_data  = "notBreaching"
  dimensions          = { LoadBalancer = var.alb_arn_suffix }
}

resource "aws_cloudwatch_metric_alarm" "api_latency_high" {
  alarm_name          = "${local.name}-api-latency-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  extended_statistic  = "p99"
  threshold           = 2.0
  alarm_description   = "API p99 latency > 2 seconds"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  treat_missing_data  = "notBreaching"
  dimensions          = { LoadBalancer = var.alb_arn_suffix }
}

resource "aws_cloudwatch_metric_alarm" "ecs_no_tasks" {
  alarm_name          = "${local.name}-ecs-no-running-tasks"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = 1
  alarm_description   = "CRITICAL: No ECS tasks running!"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  treat_missing_data  = "breaching"
  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }
}

# ── Log Metric Filters ────────────────────────────────────────
resource "aws_cloudwatch_log_metric_filter" "api_errors" {
  name           = "${local.name}-api-error-count"
  log_group_name = var.log_group
  pattern        = "[timestamp, requestId, level=ERROR, ...]"

  metric_transformation {
    name          = "ApiErrorCount"
    namespace     = "FitForge/${var.environment}"
    value         = "1"
    default_value = "0"
  }
}

resource "aws_cloudwatch_log_metric_filter" "sync_conflicts" {
  name           = "${local.name}-sync-conflicts"
  log_group_name = var.log_group
  pattern        = "Sync conflict"

  metric_transformation {
    name          = "SyncConflictCount"
    namespace     = "FitForge/${var.environment}"
    value         = "1"
    default_value = "0"
  }
}

output "dashboard_url" {
  value = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "alarms_topic_arn" { value = aws_sns_topic.alarms.arn }
