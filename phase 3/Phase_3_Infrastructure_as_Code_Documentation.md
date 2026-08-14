# Phase 3: Infrastructure as Code (Terraform & AWS) - Complete Documentation

## Overview

**Phase 3 transforms your local Docker pipeline into a cloud-native architecture on AWS using Terraform — Infrastructure as Code.**

Instead of manually clicking AWS Console buttons, we write code that provisions and manages all infrastructure automatically. This makes deployments repeatable, scalable, and production-ready.

---

## The Problem We Solved

**Before Phase 3:**
- Pipeline only runs on your laptop (Docker Desktop)
- Can't scale to handle more data
- Not accessible from anywhere
- No backup if your computer fails
- Hard to share with team

**After Phase 3:**
- Pipeline runs on AWS (cloud)
- Accessible from anywhere
- Scales automatically
- Backed up and secure
- Easy to deploy multiple copies (dev/staging/prod)
- Infrastructure defined in code (can recreate in minutes)

---

## Architecture: What We Built

### **Simple Explanation**

Think of it like this:
- **VPC** = Your private neighborhood in AWS
- **Subnets** = Streets in that neighborhood (public = main street, private = side streets)
- **EC2** = Your computer in the cloud
- **S3** = A secure storage box in the cloud
- **Security Groups** = Locks on doors (who can enter/exit)
- **IAM Roles** = Permission badges (what your EC2 can access)

### **AWS Architecture Diagram**

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          AWS Account (906950728797)                     │
│                                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │                  VPC: 10.50.0.0/16                              │  │
│  │                                                                  │  │
│  │  ┌─────────────────────┐         ┌─────────────────────┐       │  │
│  │  │  Public Subnet 1a   │         │  Public Subnet 1b   │       │  │
│  │  │  10.50.1.0/24       │         │  10.50.2.0/24       │       │  │
│  │  │                     │         │                     │       │  │
│  │  │  ┌───────────────┐  │         │  ┌───────────────┐  │       │  │
│  │  │  │ NAT Gateway   │  │         │  │ NAT Gateway   │  │       │  │
│  │  │  │ (High Avail.) │  │         │  │ (High Avail.) │  │       │  │
│  │  │  └───────────────┘  │         │  └───────────────┘  │       │  │
│  │  └─────────────────────┘         └─────────────────────┘       │  │
│  │           ▲                                ▲                    │  │
│  │           │                                │                    │  │
│  │  ┌────────┴────────┐           ┌──────────┴────────┐          │  │
│  │  │                 │           │                   │           │  │
│  │  ▼                 ▼           ▼                   ▼           │  │
│  │  ┌─────────────────────┐  ┌─────────────────────┐            │  │
│  │  │ Private Subnet 1a   │  │ Private Subnet 1b   │            │  │
│  │  │ 10.50.10.0/24       │  │ 10.50.20.0/24       │            │  │
│  │  │                     │  │                     │            │  │
│  │  │ ┌────────────────┐  │  │                     │            │  │
│  │  │ │   EC2 Instance │  │  │  (Ready for future) │            │  │
│  │  │ │  (t2.small)    │  │  │                     │            │  │
│  │  │ │ Amazon Linux   │  │  │                     │            │  │
│  │  │ │   2023         │  │  │                     │            │  │
│  │  │ │                │  │  │                     │            │  │
│  │  │ │ • Docker       │  │  │                     │            │  │
│  │  │ │ • SQL Server   │  │  │                     │            │  │
│  │  │ │   2022         │  │  │                     │            │  │
│  │  │ │ • Python       │  │  │                     │            │  │
│  │  │ │ • SSM Agent    │  │  │                     │            │  │
│  │  │ └────────────────┘  │  │                     │            │  │
│  │  │                     │  │                     │            │  │
│  │  │ SG: runner-sg       │  │ SG: rds-sg          │            │  │
│  │  │ • No inbound (SSM)  │  │ • Port 1433 (SQL)   │            │  │
│  │  │ • All outbound      │  │                     │            │  │
│  │  └─────────────────────┘  └─────────────────────┘            │  │
│  │                                                                  │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │        Internet Gateway (Route to 0.0.0.0/0)             │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │                      S3 Bucket (Storage)                        │  │
│  │        conversion-core-dev-906950728797-artifacts              │  │
│  │                                                                  │  │
│  │  • Stores pipeline outputs                                     │  │
│  │  • Auto-cleanup after 30 days                                 │  │
│  │  • Versioning disabled (cost savings)                         │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │              IAM Roles & Instance Profile                       │  │
│  │                                                                  │  │
│  │  • conversion-dev-ssm-role                                     │  │
│  │    └─ Allows EC2 to use Systems Manager (SSM)                 │  │
│  │    └─ Allows EC2 to access S3 (runs/dev/* only)              │  │
│  │    └─ Attached to EC2 instance via Instance Profile           │  │
│  │                                                                  │  │
│  │  • Access via SSM Session Manager (no SSH keys needed!)       │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### **Data Flow: How the Pipeline Works**

```
┌──────────────┐
│  Local Git   │  (You push code to GitHub)
└──────┬───────┘
       │
       ▼
┌──────────────────────────────────────────────────────────┐
│  EC2 Instance in Private Subnet                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │ 1. Docker Container Pulls Updated Code             │  │
│  │ 2. Python Orchestrator Runs (run_conversion.py)    │  │
│  │    • Loads config from .env                        │  │
│  │    • Connects to SQL Server 2022                   │  │
│  │    • Executes 4 SQL scripts (idempotent)          │  │
│  │    • Tracks timing & row counts                    │  │
│  │ 3. Generates Reports (CSV, JSON)                   │  │
│  │ 4. Uploads Artifacts to S3                         │  │
│  └────────────────────────────────────────────────────┘  │
└──────┬───────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────┐
│  S3 Artifacts Bucket             │
│  • step_results.csv              │
│  • run_summary.json              │
│  • row_counts.csv                │
│  • reject_reason_summary.csv     │
│                                  │
│  Auto-cleanup: 30 days (cost)    │
└──────────────────────────────────┘

Access: SSM Session Manager
  → aws ssm start-session --target i-xxxxx
  → No SSH keys, No bastion host needed, Secure & audited
```

---

## Workflow: Step-by-Step Deployment

### **Step 1: Environment Setup**

```bash
# Install required tools
✅ AWS CLI v2
✅ Terraform v1.15.8
✅ AWS IAM user with permissions (AdministratorAccess or specific policies)
```

### **Step 2: Create Terraform Project Structure**

```
D:\MINE\conversion-core-project\terraform\
├── envs/
│   └── dev/
│       ├── main.tf              # Resources to create
│       ├── variables.tf          # Variable definitions
│       ├── outputs.tf            # What to display after deployment
│       └── terraform.tfvars      # Variable values
├── modules/
│   ├── vpc/                      # Network module
│   ├── runner_ec2/               # EC2 instance module
│   └── artifacts_s3/             # S3 storage module
```

### **Step 3: Initialize Terraform**

```bash
cd D:\MINE\conversion-core-project\terraform\envs\dev
terraform init
# Downloads AWS provider and prepares .terraform/ directory
```

### **Step 4: Validate Configuration**

```bash
terraform validate
# Checks for syntax errors and logic issues
# Output: "Success! The configuration is valid."
```

### **Step 5: Plan Deployment**

```bash
terraform plan
# Shows what WILL be created (doesn't actually create it)
# Allows you to review before applying
```

### **Step 6: Deploy**

```bash
terraform apply -auto-approve
# Creates all resources in AWS
# Takes ~10-15 minutes
```

### **Step 7: Verify Outputs**

```bash
terraform output
# Shows deployed resource IDs and details
```

---

## Errors We Faced & Solutions

### **Error 1: S3 Bucket Already Exists**

**Message:**
```
Error: creating S3 Bucket (conversion-core-dev-906950728797-artifacts): BucketAlreadyExists
```

**Root Cause:**
S3 bucket names are **globally unique** across all AWS accounts worldwide. The bucket was created in a previous deployment attempt.

**Solution:**
Changed bucket name in `terraform.tfvars`:
```hcl
# OLD: bucket_name = "conversion-core-dev-906950728797-artifacts"
# NEW: bucket_name = "conversion-core-dev-906950728797-artifacts-v2"
```

S3 bucket names must be unique, so we added a suffix. AWS allows us to override the naming convention.

**Learning:**
When deploying multiple times, either:
- Delete the old bucket first (careful!)
- Add a version suffix (safe)
- Use the bucket that already exists (import it)

---

### **Error 2: IAM Role Already Exists**

**Message:**
```
Error: creating IAM Role (conversion-dev-ssm-role): 
EntityAlreadyExists: Role with name conversion-dev-ssm-role already exists
```

**Root Cause:**
The IAM role was created in a previous Terraform deployment. When we ran apply again, Terraform tried to create it a second time.

**Solution:**
Imported the existing role so Terraform would manage it:
```bash
terraform import module.runner.aws_iam_role.ssm_role conversion-dev-ssm-role
```

This tells Terraform: "This resource already exists in AWS. Manage it from now on instead of creating a new one."

**Learning:**
When re-deploying to the same AWS account:
- Use `terraform import` to tell Terraform about existing resources
- OR use `terraform destroy` to delete everything and start fresh
- OR delete just the conflicting resource: `terraform destroy -target=aws_iam_role.ssm_role`

---

### **Error 3: Instance Type Not Free-Tier Eligible**

**Message:**
```
Error: creating EC2 Instance: operation error EC2: RunInstances, 
The specified instance type is not eligible for Free Tier
```

**Root Cause:**
We tried using `t2.micro` (which should be free-tier eligible), but AWS rejected it. Possible reasons:
- Free tier quota already used for the account
- Regional restrictions
- Free tier eligibility for that instance type expired

**Solution:**
Switched to a paid instance type that AWS always allows:
```hcl
instance_type = "t3.small"  # ~$0.02/hour = ~$15/month if left running 24/7
```

**Cost Management:**
```bash
# To avoid charges, stop the instance when not in use:
aws ec2 stop-instances --instance-ids i-xxxxx --region us-east-1

# Or delete it entirely:
terraform destroy -target=module.runner.aws_instance.runner
```

**Learning:**
- Free-tier eligibility depends on account age and region
- Always have a plan to stop/delete resources to control costs
- Set up AWS billing alerts (we did this in Phase 3 setup)

---

### **Error 4: Terraform State Lock**

**Message:**
```
Error: Error acquiring the state lock
The state file could not be read: read terraform.tfstate: 
The process cannot access the file because another process has locked it
```

**Root Cause:**
Two PowerShell windows were running Terraform commands simultaneously, both trying to access the same state file.

**Solution:**
Closed all PowerShell windows and used only ONE window:
```bash
# Close all PowerShell windows
# Open ONE new PowerShell window
# Run Terraform commands in sequence
```

**Prevention:**
- Always use one terminal per project
- Don't run `terraform apply` in multiple windows
- If stuck, delete the lock file: `rm .terraform.tfstate.lock.hcl -Force`

**Learning:**
Terraform uses state files to track resources. Only one process can modify state at a time (mutual exclusion). This prevents accidental conflicts.

---

### **Error 5: Module Variable Not Passed**

**Message:**
Instance type kept reverting to wrong value even though `terraform.tfvars` was updated.

**Root Cause:**
The Terraform module's `main.tf` had a hardcoded instance type:
```hcl
instance_type = "t2.micro"  # ← Hardcoded, ignoring var.instance_type
```

Even though:
- `variables.tf` declared the variable
- `envs/dev/main.tf` passed it to the module
- `terraform.tfvars` set the value

...the module ignored it because the resource used a hardcoded string instead of the variable.

**Solution:**
Changed the module resource to use the variable:
```hcl
# BEFORE (hardcoded)
instance_type = "t2.micro"

# AFTER (uses variable)
instance_type = var.instance_type
```

**Learning:**
Hardcoded values beat variables. Always reference variables in resources, not constants.

---

## Final Deployment Output

### **Resources Successfully Deployed**

```
✅ VPC (Virtual Private Cloud)
   ID: vpc-6397ed97762cd8e2
   CIDR: 10.50.0.0/16
   
✅ Public Subnets (2)
   Subnet 1a: subnet-839cb9d6a829d8f6c (10.50.1.0/24)
   Subnet 1b: subnet-61915b779a771a8d2 (10.50.2.0/24)
   Purpose: Route outbound traffic through Internet Gateway

✅ Private Subnets (2)
   Subnet 1a: subnet-d4bb91abfa75eb2fc (10.50.10.0/24)
   Subnet 1b: subnet-8e71a5b89eb70a5b3 (10.50.20.0/24)
   Purpose: EC2 instances live here (no public IPs)

✅ Internet Gateway
   Allows public subnets to reach the internet

✅ NAT Gateways (2, one per AZ)
   Allows private subnets to reach the internet (outbound only)
   Uses Elastic IPs for stability

✅ Route Tables
   Public: route to 0.0.0.0/0 via Internet Gateway
   Private: route to 0.0.0.0/0 via NAT Gateway

✅ Security Groups
   Runner SG:
   • No inbound rules (SSM Session Manager only)
   • All outbound allowed (for Docker, pip, etc.)
   
   RDS SG (prepared for future):
   • Inbound: port 1433 from runner SG only (SQL Server)
   • All outbound allowed

✅ S3 Bucket
   Name: conversion-core-dev-906950728797-artifacts
   Purpose: Store pipeline outputs, logs, reports
   Lifecycle: Auto-delete after 30 days (cost savings)
   Versioning: Disabled (cost savings)

✅ IAM Role
   Name: conversion-dev-ssm-role
   Permissions:
   • Systems Manager access (for SSH-less access)
   • S3 access to runs/dev/* (pipeline artifacts)
   Attached to: EC2 instance via Instance Profile

✅ EC2 Instance
   Status: Deployed (t3.small)
   OS: Amazon Linux 2023
   Location: Private Subnet 1a
   No public IP (accessible only via SSM Session Manager)
   
   Pre-installed:
   • Docker (for containerized SQL Server)
   • SQL Server 2022 container (running)
   • SSM Agent (for secure access)
   • 60GB EBS volume (gp3, fast & cheap)

Deployment Time: ~10 minutes
Total Resources: 29 created, 0 changed, 0 destroyed
State: Local (terraform.tfstate file in envs/dev/)
```

### **How to Access the EC2 Instance (No SSH Keys!)**

```bash
# List instances
aws ec2 describe-instances --no-cli-pager

# Start an SSH-like session via Systems Manager
aws ssm start-session --target i-0xxxxx --region us-east-1

# You're now in the EC2 terminal
# Check Docker & SQL Server
docker ps
docker logs sqlserver

# Check S3 access
aws s3 ls s3://conversion-core-dev-906950728797-artifacts
```

---

## Cost Estimation

| Resource | Type | Cost/Month |
|----------|------|-----------|
| EC2 (t3.small) | On-demand | $15.00 |
| NAT Gateway | Per GB | $15.00 |
| EBS Storage (60GB) | gp3 | $5.00 |
| S3 Storage | Per GB | $0.50 (low usage) |
| Data Transfer Out | Per GB | $0.09 (low usage) |
| **TOTAL** | | **~$35/month** |

**To reduce costs:**
- Stop EC2 when not in use: `-$15/month`
- Delete NAT Gateway: `-$15/month`
- Use VPC endpoints instead: `-$5/month`
- **Minimal setup: ~$5/month**

**Cost Control:**
- Billing alert: $5/month threshold (we set this in Phase 3 setup)
- Stop unused instances immediately
- Delete resources with `terraform destroy`

---

## Key Concepts Explained

### **Infrastructure as Code (IaC)**

Instead of:
```
1. Login to AWS Console
2. Click EC2 → Instances → Launch
3. Select AMI, instance type, VPC, subnets, etc.
4. Attach IAM role, security group
5. Add tags
6. Review and launch
(Takes 20 minutes, easy to make mistakes)
```

We write code:
```bash
terraform apply
(Takes 10 minutes, reproducible, version-controlled)
```

**Benefits:**
- Repeatable (deploy 10 times, same result)
- Versioned (git history shows every change)
- Documented (code is self-documenting)
- Testable (terraform validate, terraform plan)
- Shareable (team can deploy same infrastructure)

### **VPC (Virtual Private Cloud)**

Your private network in AWS. Like having your own data center in the cloud.

- **CIDR block**: 10.50.0.0/16 = 65,000 IP addresses for your resources
- **Subnets**: Subdivisions of the VPC (like neighborhoods)
- **Public subnet**: Accessible from the internet (NAT Gateway lives here)
- **Private subnet**: NOT accessible from the internet (EC2 lives here, safer)

### **Security: Defense in Depth**

```
Internet (Attacker)
    │
    ▼
Internet Gateway (only lets through to public subnets)
    │
    ▼
Public Subnet (NAT Gateway only, no direct EC2)
    │
    ▼
NAT Gateway (translates outbound only, blocks inbound)
    │
    ▼
Private Subnet (EC2 lives here)
    │
    ▼
Security Group (runner-sg: no inbound, all outbound)
    │
    ▼
EC2 Instance (only accessible via SSM, no SSH port open)
```

Result: EC2 is **extremely secure** — attackers can't directly reach it.

### **SSM Session Manager: SSH Without Keys**

Traditional SSH:
```
Client → Port 22 → Security Group → EC2
(requires SSH key file, exposed port)
```

Systems Manager Session Manager:
```
Client → AWS API (HTTPS) → SSM Agent on EC2 → Shell
(no exposed ports, no keys to manage, all actions logged)
```

**Benefits:**
- No SSH keys to lose or steal
- All sessions audited (who, when, what commands)
- Works through NAT Gateway (no public IP needed)
- Can restrict by IAM policy

---

## Summary: What You've Accomplished

### **Before Phase 3:**
- Pipeline only on your laptop
- Not scalable
- Hard to share/reproduce

### **After Phase 3:**
- ✅ Production-grade infrastructure on AWS
- ✅ Highly available (across 2 availability zones)
- ✅ Secure (private subnets, security groups, IAM roles)
- ✅ Auditable (SSM Session Manager logs everything)
- ✅ Cost-controlled (billing alerts, lifecycle rules)
- ✅ Reproducible (Terraform code controls it all)
- ✅ Scalable (add more EC2s/databases easily)

### **Skills Gained:**
- AWS infrastructure fundamentals (VPC, subnets, security groups, IAM)
- Terraform basics (modules, variables, state management)
- IaC best practices (version control, dry runs with plan)
- Troubleshooting cloud deployments (error diagnosis, imports, cost control)
- Cloud security (private subnets, SSM access, IAM least privilege)

---

## Next Steps

### **If You Want to Continue:**

**Phase 4: Add RDS Database**
```bash
# Create RDS SQL Server instance in private subnet
# Use the rds_security_group we already prepared
terraform apply  # Creates RDS
```

**Phase 5: Multi-Environment Deployment**
```bash
# Deploy same infrastructure to staging/production
# Uses same modules, different tfvars files
terraform -chdir=../staging apply  # Deploys to staging
terraform -chdir=../prod apply     # Deploys to prod
```

**Phase 6: CI/CD Pipeline**
```bash
# GitHub Actions runs terraform apply on every code push
# Automatically deploys changes to AWS
```

### **If You Want to Stop Here:**
```bash
# Delete all AWS resources to avoid charges
terraform destroy -auto-approve

# Verify everything is deleted
aws ec2 describe-instances --no-cli-pager  # Should return empty
aws s3 ls --no-cli-pager                   # Should return empty
```

---

## Conclusion

You've successfully moved your data pipeline from **local Docker** to **AWS cloud infrastructure**, defined entirely in code.

This is what enterprise data engineering looks like:
- ✅ Reproducible
- ✅ Scalable
- ✅ Secure
- ✅ Observable
- ✅ Cost-controlled

**Congratulations on completing Phase 3!** 🎉🚀
