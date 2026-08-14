# Phase 5: Multi-Environment Infrastructure
# Supports dev, staging, and production environments
# Single codebase, different configurations per environment

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      environment = var.environment
      project     = var.project_name
      managed_by  = "terraform"
      phase       = "phase5"
    }
  }
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}

# Local values for environment-specific settings
locals {
  environment_config = {
    dev = {
      instance_class       = "db.t3.micro"
      allocated_storage    = 50
      backup_retention     = 3
      multi_az             = false
      enable_monitoring    = true
      auto_scaling_enabled = false
      cost_optimization    = true
    }
    staging = {
      instance_class       = "db.t3.micro"
      allocated_storage    = 50
      backup_retention     = 7
      multi_az             = false
      enable_monitoring    = true
      auto_scaling_enabled = false
      cost_optimization    = true
    }
    production = {
      instance_class       = "db.t3.small"
      allocated_storage    = 100
      backup_retention     = 30
      multi_az             = true
      enable_monitoring    = true
      auto_scaling_enabled = true
      cost_optimization    = false
    }
  }

  config = local.environment_config[var.environment]

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    CreatedAt   = timestamp()
  }
}

# KMS Key for encryption
resource "aws_kms_key" "rds_key" {
  description             = "KMS key for RDS encryption - ${var.environment}"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-rds-key"
  })
}

resource "aws_kms_alias" "rds_key_alias" {
  name          = "alias/${var.project_name}-${var.environment}-rds"
  target_key_id = aws_kms_key.rds_key.key_id
}

# RDS Subnet Group
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-${var.environment}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-db-subnet-group"
  })
}

# Parameter Group
resource "aws_db_parameter_group" "sql_server" {
  family = "sqlserver-se-15.0"
  name   = "${var.project_name}-${var.environment}-params"

  parameter {
    name  = "max server memory (MB)"
    value = local.config.instance_class == "db.t3.micro" ? "512" : "1536"
  }

  tags = local.common_tags
}

# Option Group
resource "aws_db_option_group" "sql_server" {
  name                     = "${var.project_name}-${var.environment}-options"
  option_group_description = "Option group for ${var.environment}"
  engine_name              = "sqlserver-se"
  major_engine_version     = "15"

  tags = local.common_tags
}

# RDS Instance
resource "aws_db_instance" "main" {
  identifier = "${var.project_name}-${var.environment}-db"

  # Engine
  engine               = "sqlserver-se"
  engine_version       = "15.00.4372.2.v1"
  instance_class       = local.config.instance_class
  allocated_storage    = local.config.allocated_storage
  storage_type         = "gp3"
  storage_encrypted    = true
  kms_key_id           = aws_kms_key.rds_key.arn

  # Database
  db_name  = replace("${var.project_name}${var.environment}", "-", "")
  username = var.db_username
  password = var.db_password

  # Network
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.rds_security_group_id]
  publicly_accessible    = false

  # Backup
  backup_retention_period = local.config.backup_retention
  backup_window          = "03:00-04:00"
  copy_tags_to_snapshot  = true

  # Maintenance
  maintenance_window = "sun:04:00-sun:05:00"
  auto_minor_version_upgrade = var.environment != "production" ? true : false

  # Monitoring
  enabled_cloudwatch_logs_exports = ["agent", "error"]
  monitoring_interval    = local.config.enable_monitoring ? 60 : 0
  monitoring_role_arn    = local.config.enable_monitoring ? aws_iam_role.rds_monitoring[0].arn : null

  # High Availability
  multi_az = local.config.multi_az

  # Protection
  deletion_protection = var.environment == "production" ? true : false
  skip_final_snapshot = var.environment == "dev" ? true : false
  final_snapshot_identifier = var.environment != "dev" ? "${var.project_name}-${var.environment}-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}" : null

  # Configuration
  parameter_group_name = aws_db_parameter_group.sql_server.name
  option_group_name    = aws_db_option_group.sql_server.name

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-db"
  })

  depends_on = [
    aws_iam_role_policy.rds_monitoring
  ]
}

# IAM Role for Monitoring (only if enabled)
resource "aws_iam_role" "rds_monitoring" {
  count = local.config.enable_monitoring ? 1 : 0
  name  = "${var.project_name}-${var.environment}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  count      = local.config.enable_monitoring ? 1 : 0
  role       = aws_iam_role.rds_monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

resource "aws_iam_role_policy" "rds_monitoring" {
  count = local.config.enable_monitoring ? 1 : 0
  name  = "${var.project_name}-${var.environment}-rds-monitoring-policy"
  role  = aws_iam_role.rds_monitoring[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:PutRetentionPolicy"
        ]
        Resource = "arn:aws:logs:${data.aws_caller_identity.current.account_id}:log-group:/aws/rds/*"
      }
    ]
  })
}

# CloudWatch Alarms
resource "aws_cloudwatch_metric_alarm" "cpu" {
  count               = local.config.enable_monitoring ? 1 : 0
  alarm_name          = "${var.project_name}-${var.environment}-rds-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.environment == "production" ? "75" : "85"
  alarm_description   = "Alert when ${var.environment} RDS CPU exceeds threshold"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "storage" {
  count               = local.config.enable_monitoring ? 1 : 0
  alarm_name          = "${var.project_name}-${var.environment}-rds-low-storage"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "5368709120" # 5 GB in bytes
  alarm_description   = "Alert when ${var.environment} RDS storage below 5 GB"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = local.common_tags
}

# Outputs
output "rds_endpoint" {
  description = "RDS endpoint address"
  value       = aws_db_instance.main.endpoint
}

output "rds_instance_id" {
  description = "RDS instance identifier"
  value       = aws_db_instance.main.id
}

output "rds_database_name" {
  description = "Database name"
  value       = aws_db_instance.main.db_name
}

output "rds_port" {
  description = "RDS port"
  value       = aws_db_instance.main.port
}

output "rds_arn" {
  description = "RDS ARN"
  value       = aws_db_instance.main.arn
}

output "connection_string" {
  description = "SQL Server connection string"
  value       = "Server=${aws_db_instance.main.address};Database=${aws_db_instance.main.db_name};User Id=${var.db_username};Encrypt=true;TrustServerCertificate=true;"
  sensitive   = true
}

output "environment_config" {
  description = "Current environment configuration"
  value = {
    instance_class    = local.config.instance_class
    allocated_storage = local.config.allocated_storage
    backup_retention  = local.config.backup_retention
    multi_az          = local.config.multi_az
    environment       = var.environment
  }
}
