# Phase 4: RDS SQL Server Database
# Managed database instance with automated backups and high security

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data source to get current AWS account ID
data "aws_caller_identity" "current" {}

# KMS key for RDS encryption
resource "aws_kms_key" "rds_key" {
  description             = "KMS key for RDS encryption (${var.project_name}-${var.environment})"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-rds-key"
  })
}

resource "aws_kms_alias" "rds_key_alias" {
  name          = "alias/${var.project_name}-${var.environment}-rds"
  target_key_id = aws_kms_key.rds_key.key_id
}

# RDS Subnet Group (required for RDS in VPC)
resource "aws_db_subnet_group" "rds" {
  name       = "${var.project_name}-${var.environment}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-db-subnet-group"
  })
}

# RDS SQL Server Instance
resource "aws_db_instance" "sql_server" {
  # Identifiers
  identifier = "${var.project_name}-${var.environment}-sqlserver"
  
  # Engine configuration
  engine               = "sqlserver-se"  # SQL Server Standard Edition
  engine_version       = "15.00.4372.2.v1"  # SQL Server 2022
  instance_class       = var.db_instance_class  # db.t3.small
  allocated_storage    = var.db_allocated_storage  # 100 GB
  storage_type         = "gp3"  # General Purpose (fast, cost-effective)
  storage_encrypted    = true
  kms_key_id           = aws_kms_key.rds_key.arn

  # Database credentials
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  # Network configuration
  db_subnet_group_name   = aws_db_subnet_group.rds.name
  vpc_security_group_ids = [var.rds_security_group_id]
  publicly_accessible    = false  # Private, not accessible from internet

  # Backup configuration
  backup_retention_period = var.backup_retention_days  # 7 days
  backup_window          = "03:00-04:00"  # 3 AM UTC
  copy_tags_to_snapshot  = true
  
  # Maintenance
  maintenance_window = "sun:04:00-sun:05:00"  # Sunday 4 AM UTC
  auto_minor_version_upgrade = true

  # Monitoring
  enabled_cloudwatch_logs_exports = [
    "agent",
    "error",
    "general",
    "slowquery"
  ]
  monitoring_interval    = 60  # 1 minute detailed monitoring
  monitoring_role_arn    = aws_iam_role.rds_monitoring.arn
  performance_insights_enabled = true
  performance_insights_retention_period = 7

  # High Availability (Single-AZ for cost savings)
  multi_az = false

  # Deletion protection
  deletion_protection = true
  skip_final_snapshot = false
  final_snapshot_identifier = "${var.project_name}-${var.environment}-sqlserver-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"

  # Options
  option_group_name = aws_db_option_group.sql_server.name

  # Parameters
  parameter_group_name = aws_db_parameter_group.sql_server.name

  # IAM database authentication
  iam_database_authentication_enabled = true

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-sqlserver"
    Type = "RDS"
  })

  depends_on = [
    aws_iam_role_policy.rds_monitoring,
    aws_db_subnet_group.rds
  ]
}

# Parameter Group for SQL Server
resource "aws_db_parameter_group" "sql_server" {
  family = "sqlserver-se-15.0"
  name   = "${var.project_name}-${var.environment}-sqlserver-params"

  parameter {
    name  = "max server memory (MB)"
    value = "1536"  # Limit memory usage
    apply_method = "immediate"
  }

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-sqlserver-params"
  })
}

# Option Group for SQL Server
resource "aws_db_option_group" "sql_server" {
  name                     = "${var.project_name}-${var.environment}-sqlserver-options"
  option_group_description = "Option group for SQL Server"
  engine_name              = "sqlserver-se"
  major_engine_version     = "15"

  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-sqlserver-options"
  })
}

# IAM Role for RDS Monitoring
resource "aws_iam_role" "rds_monitoring" {
  name = "${var.project_name}-${var.environment}-rds-monitoring-role"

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

  tags = var.common_tags
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

resource "aws_iam_role_policy" "rds_monitoring" {
  name = "${var.project_name}-${var.environment}-rds-monitoring-policy"
  role = aws_iam_role.rds_monitoring.id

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

# CloudWatch Alarms for monitoring
resource "aws_cloudwatch_metric_alarm" "rds_cpu" {
  alarm_name          = "${var.project_name}-${var.environment}-rds-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "Alert when RDS CPU exceeds 80%"
  alarm_actions       = []

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.sql_server.id
  }

  tags = var.common_tags
}

resource "aws_cloudwatch_metric_alarm" "rds_storage" {
  alarm_name          = "${var.project_name}-${var.environment}-rds-low-storage"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "10737418240"  # 10 GB in bytes
  alarm_description   = "Alert when RDS storage is below 10 GB"
  alarm_actions       = []

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.sql_server.id
  }

  tags = var.common_tags
}

# Outputs
output "rds_endpoint" {
  description = "RDS SQL Server endpoint address"
  value       = aws_db_instance.sql_server.endpoint
}

output "rds_port" {
  description = "RDS SQL Server port"
  value       = aws_db_instance.sql_server.port
}

output "rds_database_name" {
  description = "RDS database name"
  value       = aws_db_instance.sql_server.db_name
}

output "rds_instance_id" {
  description = "RDS instance identifier"
  value       = aws_db_instance.sql_server.id
}

output "rds_resource_id" {
  description = "RDS resource ID"
  value       = aws_db_instance.sql_server.resource_id
}

output "rds_arn" {
  description = "RDS instance ARN"
  value       = aws_db_instance.sql_server.arn
}

output "rds_security_group_id" {
  description = "RDS security group ID"
  value       = var.rds_security_group_id
}

output "kms_key_id" {
  description = "KMS key used for encryption"
  value       = aws_kms_key.rds_key.id
}

output "connection_string" {
  description = "SQL Server connection string"
  value       = "Server=${aws_db_instance.sql_server.address};Database=${var.db_name};User Id=${var.db_username};Encrypt=true;TrustServerCertificate=true;"
  sensitive   = true
}
