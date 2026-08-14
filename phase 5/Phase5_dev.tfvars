# Phase 5: Development Environment Configuration
# Minimal resources for testing and development
# Cost: ~$10/month (using free tier optimization)

aws_region = "us-east-1"
project_name = "conversion-core"
environment = "dev"

# Use Phase 3 outputs
private_subnet_ids = [
  "subnet-d4bb91abfa75eb2fc",
  "subnet-8e71a5b89eb70a5b3"
]

rds_security_group_id = "sg-0668a78b6de916201"

# Database credentials
db_username = "admin"
db_password = "DevPassword123!"
