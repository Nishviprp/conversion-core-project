# Phase 4: Managed RDS Database - Complete Documentation

## Overview

**Phase 4 adds a production-grade managed SQL Server database to your architecture.**

Instead of running SQL Server in a Docker container on EC2, we're using AWS RDS (Relational Database Service) — a fully managed database with:
- ✅ Automatic backups (7-day retention)
- ✅ Encryption at rest & in transit
- ✅ Automatic failover (Single-AZ for now, upgradeable to Multi-AZ)
- ✅ Performance monitoring & CloudWatch alarms
- ✅ IAM database authentication
- ✅ Point-in-time recovery

---

## Architecture: What We're Adding

### **Before Phase 4 (Current State)**
```
EC2 Instance (Private Subnet)
    ↓
Docker Container
    ↓
SQL Server 2022
    ↓
Data on ephemeral EBS volume
```

**Problems:**
- Database lives on EC2 (competes for resources)
- If EC2 fails, database is lost
- Backups are manual
- No separation of concerns

---

### **After Phase 4 (New State)**
```
EC2 Instance (Private Subnet)        RDS SQL Server (Private Subnet)
    ↓                                        ↑
Application Layer                   Managed Database Layer
    ↓                                        ↑
Network Connection (Port 1433, encrypted)
    
Security Group (rds-sg):
• Allows port 1433 from EC2 only
• No public access
• Encrypted connection
```

**Benefits:**
- Database managed by AWS (automatic patching, backups, failover)
- EC2 resources dedicated to application
- Separate scaling (database scales independently)
- High availability (Multi-AZ optional)
- Better security (no public access)

---

## Deployment Instructions

### **Prerequisites**
- ✅ Phase 3 infrastructure deployed (VPC, EC2, security groups)
- ✅ Terraform installed
- ✅ AWS CLI configured
- ✅ Phase 3 outputs (subnet IDs, security group IDs)

### **Step 1: Get Phase 3 Outputs**

From your Phase 3 deployment, you need:
```bash
# Run in your Phase 3 directory
cd D:\MINE\conversion-core-project\terraform\envs\dev
terraform output

# Copy these values:
# - private_subnet_ids (2 values)
# - rds_security_group_id
```

**Example output:**
```
private_subnet_ids = [
  "subnet-d4bb91abfa75eb2fc",
  "subnet-8e71a5b89eb70a5b3"
]
rds_security_group_id = "sg-0668a78b6de916201"
```

### **Step 2: Create Phase 4 Terraform Directory**

```bash
# Create new directory for Phase 4
mkdir D:\MINE\conversion-core-project\terraform\phase4-rds
cd D:\MINE\conversion-core-project\terraform\phase4-rds

# Copy the provided files:
# - phase4_rds_main.tf (main configuration)
# - phase4_rds_variables.tf (variable definitions)
# - phase4_rds_terraform.tfvars (values)
```

### **Step 3: Update Configuration Values**

Edit `phase4_rds_terraform.tfvars` with your Phase 3 outputs:

```hcl
# Replace with your actual values from Phase 3
private_subnet_ids = [
  "subnet-YOUR-SUBNET-1",  # Your actual subnet ID
  "subnet-YOUR-SUBNET-2"   # Your actual subnet ID
]

rds_security_group_id = "sg-YOUR-SECURITY-GROUP"  # Your actual SG ID

# Change password to something secure!
db_password = "YourSecurePassword123!"  # Min 8 chars, uppercase, lowercase, number, special char
```

### **Step 4: Initialize Terraform**

```bash
cd D:\MINE\conversion-core-project\terraform\phase4-rds

terraform init
# Downloads AWS provider and prepares .terraform/
```

### **Step 5: Review the Plan**

```bash
terraform plan
# Shows what will be created without actually creating it
# Review the output carefully!
```

### **Step 6: Deploy**

```bash
terraform apply
# Type 'yes' when prompted
# Deployment takes 10-15 minutes (RDS is slower than EC2)
```

### **Step 7: Get Connection Details**

```bash
terraform output
# Shows RDS endpoint and connection string
```

---

## What Gets Created

### **1. RDS SQL Server Instance**

| Property | Value | Details |
|----------|-------|---------|
| **Database Engine** | SQL Server 2022 SE | Standard Edition (fully featured) |
| **Instance Class** | db.t3.small | 2 vCPU, 2GB RAM |
| **Storage** | 100 GB gp3 | Fast, general-purpose storage |
| **Location** | Private subnet | Not accessible from internet |
| **Encryption** | KMS AES-256 | At-rest encryption |
| **Backup Retention** | 7 days | Automated daily backups |
| **Maintenance Window** | Sunday 4 AM UTC | Automatic patching |
| **Monitoring** | Enhanced (1 min) | CloudWatch metrics & logs |
| **Cost** | ~$60/month | Plus backup storage (~$5/month) |

### **2. Security Configuration**

**Inbound (what's allowed in):**
- Port 1433 from EC2's security group ONLY
- No internet access
- No SSH

**Outbound (what's allowed out):**
- All traffic (so database can reach AWS services)

**Encryption:**
- KMS key created for at-rest encryption
- TLS for in-transit encryption
- IAM database authentication available

### **3. Backup Strategy**

```
Every day at 3 AM UTC:
├── Automated backup created
├── Stored in S3 (encrypted)
├── Retained for 7 days
└── Can restore to any point in time

Cost: ~$5/month for 7-day retention
```

### **4. Monitoring**

**CloudWatch Alarms:**
- High CPU (> 80%) — alerts if database is overloaded
- Low Storage (< 10GB) — alerts if running out of space

**CloudWatch Logs:**
- Error logs (SQL errors, connection failures)
- Agent logs (RDS agent activity)
- General logs (all SQL commands)

**Performance Insights:**
- Real-time database performance data
- Shows what's consuming resources

### **5. Network Architecture**

```
Internet (Outside AWS)
    ↓
Internet Gateway (blocked for RDS)
    ↓
Public Subnets (no RDS here)
    ↓
NAT Gateways
    ↓
Private Subnets (RDS lives here)
    ├── RDS Subnet Group
    │   ├── Subnet 1a (10.50.10.0/24)
    │   └── Subnet 1b (10.50.20.0/24)
    │
    └── RDS Instance
        └── Port 1433 (SQL Server)
            ↑
            └── EC2 instance (only allowed client)
```

Result: **RDS is secure, redundant, and isolated from the internet.**

---

## Configuration Options Explained

### **Instance Classes (Performance & Cost)**

| Class | CPU | RAM | Network | Price/Month | Use Case |
|-------|-----|-----|---------|-----------|----------|
| db.t3.micro | 2 | 1 GB | Low | $25 | Development/testing |
| **db.t3.small** | 2 | 2 GB | Moderate | $60 | Production workloads ⭐ |
| db.t3.medium | 2 | 4 GB | Moderate | $120 | Busy production |
| db.r6i.large | 2 | 16 GB | High | $500+ | Memory-intensive |

**We chose: db.t3.small** (good balance of performance and cost)

---

### **Storage Types**

| Type | Performance | Cost | Use Case |
|------|-----------|------|----------|
| gp2 | Good | Moderate | General purpose (old) |
| **gp3** | Better | Moderate | General purpose (modern) ⭐ |
| io1 | Best | High | I/O intensive |

**We chose: gp3** (fast and cost-effective)

---

### **Backup Retention Strategies**

| Strategy | Cost | Recovery | Use Case |
|----------|------|----------|----------|
| **7 days** | $5/month | Back 1 week | Development ⭐ |
| 30 days | $20/month | Back 1 month | Production |
| 35 days | $30/month | Maximum | Critical systems |

**We chose: 7 days** (good balance for non-critical workloads)

---

### **High Availability Options**

| Config | Failover | Cost Impact | Use Case |
|--------|----------|------------|----------|
| **Single-AZ** | None (manual recovery) | Baseline | Development ⭐ |
| Multi-AZ | Automatic (seconds) | +100% | Production |

**We chose: Single-AZ** (cost savings for non-critical workload)

**To upgrade to Multi-AZ later:**
```bash
# Just change in terraform.tfvars
enable_multi_az = true

terraform apply
# RDS handles the upgrade automatically
```

---

## Connecting from EC2 to RDS

### **From EC2 (Bash)**

```bash
# SSH into EC2 (via SSM Session Manager)
aws ssm start-session --target i-xxxxx

# Install SQL Server tools
sudo yum install -y mssql-tools

# Connect to RDS
sqlcmd -S conversion-core-dev-sqlserver.xxx.rds.amazonaws.com \
       -U admin \
       -P "YourPassword123!" \
       -d ConversionDB

# Test connection
1> SELECT @@version
2> GO
```

### **From Python (Docker on EC2)**

```python
import pyodbc

connection_string = (
    'Driver={ODBC Driver 17 for SQL Server};'
    'Server=conversion-core-dev-sqlserver.xxx.rds.amazonaws.com;'
    'Database=ConversionDB;'
    'UID=admin;'
    'PWD=YourPassword123!;'
    'Encrypt=yes;'
    'TrustServerCertificate=yes;'
)

conn = pyodbc.connect(connection_string)
cursor = conn.cursor()
cursor.execute("SELECT @@version")
print(cursor.fetchone())
```

### **Connection String Format**

```
Server=<RDS_ENDPOINT>
Database=ConversionDB
User Id=admin
Password=<YOUR_PASSWORD>
Encrypt=true
TrustServerCertificate=true
Connection Timeout=30
```

**RDS Endpoint example:** `conversion-core-dev-sqlserver.c9akciq32.us-east-1.rds.amazonaws.com`

---

## Cost Breakdown

### **Monthly Costs**

| Component | Cost | Notes |
|-----------|------|-------|
| RDS Instance (db.t3.small) | $60 | 2 vCPU, 2GB RAM, on-demand |
| Storage (100 GB gp3) | $10 | General purpose SSD |
| Backup Storage | $5 | 7-day retention |
| Enhanced Monitoring | $1 | 1-minute granularity |
| **TOTAL** | **$76/month** | Can reduce by stopping instance |

### **Cost Optimization Tips**

1. **Stop when not in use:** `-$60/month` (keep for 7 days only)
   ```bash
   aws rds stop-db-instance --db-instance-identifier conversion-core-dev-sqlserver
   # Stops charges (only $0.005 per vCPU-day stopped)
   ```

2. **Use Reserved Instances:** `-$20/month` (commit to 1 year)

3. **Reduce retention period:** `-$2/month` (backup 3 days instead of 7)

4. **Single-AZ only:** Already done (saves ~$60/month vs Multi-AZ)

---

## Terraform Code Structure

### **Main File (phase4_rds_main.tf)**

Contains:
- KMS encryption key
- RDS subnet group
- RDS instance configuration
- Parameter and option groups
- IAM roles for monitoring
- CloudWatch alarms
- Outputs

### **Variables File (phase4_rds_variables.tf)**

Defines:
- `aws_region` — Region to deploy
- `db_instance_class` — Instance size
- `db_allocated_storage` — Storage size
- `db_password` — Master password
- `backup_retention_days` — Backup duration
- `enable_multi_az` — High availability toggle

### **Values File (phase4_rds_terraform.tfvars)**

Sets actual values:
- Subnet IDs (from Phase 3)
- Security group ID (from Phase 3)
- Passwords and credentials
- Backup retention (7 days)

---

## Deployment Outputs

After `terraform apply`, you'll receive:

```
rds_endpoint = "conversion-core-dev-sqlserver.c9akciq32.us-east-1.rds.amazonaws.com:1433"
rds_port = 1433
rds_database_name = "ConversionDB"
rds_instance_id = "conversion-core-dev-sqlserver"
rds_arn = "arn:aws:rds:us-east-1:906950728797:db:conversion-core-dev-sqlserver"
kms_key_id = "arn:aws:kms:us-east-1:906950728797:key/xxxxx"

connection_string = "Server=conversion-core-dev-sqlserver.xxx.us-east-1.rds.amazonaws.com;Database=ConversionDB;User Id=admin;Encrypt=true;TrustServerCertificate=true;"
```

---

## Migration from Docker to RDS

### **Option 1: Keep Both (Recommended for now)**

- Keep SQL Server Docker container on EC2 (for local development)
- Use RDS for production workload (managed, reliable)
- EC2 can still connect to RDS via Security Group rules

### **Option 2: Move to RDS Only**

Stop Docker container and migrate data:
```bash
# On EC2, backup Docker database
docker exec sqlserver /opt/mssql-tools/bin/sqlcmd \
  -S localhost \
  -U sa \
  -P "$MSSQL_SA_PASSWORD" \
  -Q "BACKUP DATABASE ConversionDB TO DISK='/var/opt/mssql/backup/backup.bak'"

# Copy backup to S3
aws s3 cp /var/opt/mssql/backup/backup.bak s3://your-bucket/

# Restore to RDS
# (More complex, requires AWS Database Migration Service or manual restore)
```

---

## Monitoring & Maintenance

### **Monitor CPU**
```bash
aws cloudwatch get-metric-statistics \
  --namespace AWS/RDS \
  --metric-name CPUUtilization \
  --dimensions Name=DBInstanceIdentifier,Value=conversion-core-dev-sqlserver \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-02T00:00:00Z \
  --period 300 \
  --statistics Average
```

### **Check Backup Status**
```bash
aws rds describe-db-instances \
  --db-instance-identifier conversion-core-dev-sqlserver \
  --query 'DBInstances[0].[LatestRestorableTime,PreferredBackupWindow]'
```

### **View Logs**
```bash
aws logs tail /aws/rds/instance/conversion-core-dev-sqlserver/error --follow
```

---

## Troubleshooting

### **Can't Connect to RDS**

**Check 1:** Security group allows EC2
```bash
aws ec2 describe-security-groups --group-ids sg-0668a78b6de916201
# Look for: Port 1433 from EC2's security group
```

**Check 2:** RDS is ready
```bash
aws rds describe-db-instances --db-instance-identifier conversion-core-dev-sqlserver \
  --query 'DBInstances[0].DBInstanceStatus'
# Should show: "available"
```

**Check 3:** Test from EC2
```bash
# SSH into EC2
aws ssm start-session --target i-xxxxx

# Test connectivity
telnet <RDS_ENDPOINT> 1433
# Should connect (not give "Connection refused")
```

---

## Next Steps

### **After Phase 4 (Optional)**

**Phase 5: Multi-Environment Deployment**
- Deploy same infrastructure to staging & production
- Different tfvars for different environments
- Same Terraform code, different variables

**Phase 6: CI/CD Automation**
- GitHub Actions runs Terraform automatically
- Every code push triggers deployment
- Automated testing before apply

**Phase 7: Data Pipeline Integration**
- Update Python orchestrator to use RDS instead of Docker SQL
- Keep EC2 for application layer, RDS for data layer
- Separation of concerns achieved

---

## Summary

**Phase 4 transforms your architecture:**

```
Phase 1-3: Single-instance monolith
  EC2 (compute + database)
  ↓
Phase 4: Microservices pattern
  EC2 (compute)        +        RDS (managed database)
  Application Layer               Data Layer
```

**Benefits achieved:**
✅ Scalable (database grows independently)
✅ Reliable (managed backups & failover)
✅ Secure (encrypted, private, no public access)
✅ Observable (CloudWatch monitoring)
✅ Maintainable (AWS handles patching)

**You now have enterprise-grade infrastructure!** 🚀

---

## Appendix: Common Tasks

### **Stop RDS to Save Money**
```bash
aws rds stop-db-instance --db-instance-identifier conversion-core-dev-sqlserver
# Saves ~$60/month while stopped (max 7 days)
```

### **Upgrade Instance Type**
```bash
# Edit terraform.tfvars
db_instance_class = "db.t3.medium"  # Upgrade to 4GB RAM

terraform apply
# RDS applies change during maintenance window (automatic)
```

### **Increase Backup Retention**
```bash
# Edit terraform.tfvars
backup_retention_days = 30  # Keep 30 days of backups

terraform apply
# Increases cost by ~$15/month
```

### **Enable Multi-AZ**
```bash
# Edit terraform.tfvars
enable_multi_az = true

terraform apply
# Doubles cost (~+$60/month) but enables automatic failover
```

### **Delete RDS (Careful!)**
```bash
terraform destroy
# Asks for confirmation
# Type 'yes' to delete
# RDS creates final snapshot (for recovery)
```

---

## Conclusion

**You've now completed Phase 4!** 🎉

Your conversion-core pipeline now has:
- ✅ Phase 1: Local Docker + SQL Server
- ✅ Phase 2: Python orchestration
- ✅ Phase 3: AWS VPC + EC2 + S3
- ✅ Phase 4: Managed RDS database

**This is production-ready architecture suitable for:**
- Enterprise data pipelines
- Microservices applications
- Scalable workloads
- Mission-critical systems

**Next: Post Phase 4 on LinkedIn and celebrate!** 🚀
