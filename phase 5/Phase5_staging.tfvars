# Phase 5: Staging Environment Configuration
# Mid-sized resources for pre-production testing
# Cost: ~$15/month (using free tier optimization)

aws_region = "us-east-1"
project_name = "conversion-core"
environment = "staging"

# Use same subnets as dev (from Phase 3)
private_subnet_ids = [
  "subnet-d4bb91abfa75eb2fc",
  "subnet-8e71a5b89eb70a5b3"
]

rds_security_group_id = "sg-0668a78b6de916201"

# Database credentials
db_username = "admin"
db_password = "StagingPassword123!"
