variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "conversion-core"
}

variable "environment" {
  description = "Environment (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    project = "conversion-core"
    env     = "dev"
    managed = "terraform"
    phase   = "phase4"
  }
}

# VPC Configuration (from Phase 3)
variable "private_subnet_ids" {
  description = "Private subnet IDs where RDS will be deployed"
  type        = list(string)
  default     = [
    "subnet-d4bb91abfa75eb2fc",  # us-east-1a
    "subnet-8e71a5b89eb70a5b3"   # us-east-1b
  ]
}

variable "rds_security_group_id" {
  description = "Security group ID for RDS (created in Phase 3)"
  type        = string
  default     = "sg-0668a78b6de916201"
}

# RDS Configuration
variable "db_instance_class" {
  description = "RDS instance class (db.t3.small = 2 vCPU, 2GB RAM)"
  type        = string
  default     = "db.t3.small"
  
  validation {
    condition     = can(regex("^db\\.", var.db_instance_class))
    error_message = "Instance class must start with 'db.'"
  }
}

variable "db_allocated_storage" {
  description = "Initial allocated storage in GB"
  type        = number
  default     = 100
  
  validation {
    condition     = var.db_allocated_storage >= 20 && var.db_allocated_storage <= 65536
    error_message = "Storage must be between 20 and 65536 GB"
  }
}

variable "db_name" {
  description = "Name of the default database to create"
  type        = string
  default     = "ConversionDB"
}

variable "db_username" {
  description = "Master username for database"
  type        = string
  default     = "admin"
  sensitive   = true
}

variable "db_password" {
  description = "Master password for database (min 8 chars, must contain uppercase, lowercase, number, special char)"
  type        = string
  sensitive   = true
  
  validation {
    condition     = length(var.db_password) >= 8
    error_message = "Password must be at least 8 characters"
  }
}

variable "backup_retention_days" {
  description = "Number of days to retain automated backups"
  type        = number
  default     = 7
  
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "Retention days must be between 1 and 35"
  }
}

variable "enable_multi_az" {
  description = "Enable Multi-AZ deployment (automatic failover)"
  type        = bool
  default     = false
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection"
  type        = bool
  default     = true
}
