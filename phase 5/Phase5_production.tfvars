# Phase 5: Production Environment Configuration
# Full resources with high availability for production
# Cost: ~$60/month (Multi-AZ enabled, larger instance)

aws_region = "us-east-1"
project_name = "conversion-core"
environment = "production"

# Use same subnets as dev (from Phase 3)
private_subnet_ids = [
  "subnet-d4bb91abfa75eb2fc",
  "subnet-8e71a5b89eb70a5b3"
]

rds_security_group_id = "sg-0668a78b6de916201"

# Database credentials (CHANGE THESE IN PRODUCTION)
db_username = "admin"
db_password = "ProductionPassword123!"
