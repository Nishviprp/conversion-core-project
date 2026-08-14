# Phase 4: RDS SQL Server Configuration

# AWS Configuration
aws_region = "us-east-1"

# Project Configuration
project_name = "conversion-core"
environment  = "dev"

# Common Tags
common_tags = {
  project = "conversion-core"
  env     = "dev"
  managed = "terraform"
  phase   = "phase4-rds"
}

# VPC Configuration (from Phase 3 outputs)
# These values come from your Phase 3 deployment
private_subnet_ids = [
  "subnet-d4bb91abfa75eb2fc",  # Private Subnet 1a (us-east-1a)
  "subnet-8e71a5b89eb70a5b3"   # Private Subnet 1b (us-east-1b)
]

# Security Group from Phase 3
rds_security_group_id = "sg-0668a78b6de916201"

# RDS Configuration
db_instance_class   = "db.t3.small"  # 2 vCPU, 2GB RAM, ~$60/month
db_allocated_storage = 100            # 100 GB (starts small, auto-scales)
db_name             = "ConversionDB"

# Database Credentials
# IMPORTANT: Change these to secure values in production!
db_username = "admin"
db_password = "ConversionCore123!"  # Min 8 chars, must have uppercase, lowercase, number, special char

# Backup Configuration
backup_retention_days = 7  # Daily automated backups, 7-day retention (~$5/month)

# High Availability
enable_multi_az = false  # Single-AZ only (save cost)

# Deletion Protection
enable_deletion_protection = true  # Prevent accidental deletion
