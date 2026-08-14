# Conversion Core Project

A production-grade multi-phase cloud engineering project demonstrating end-to-end data pipeline architecture from local development to cloud deployment.

## 🎯 Project Overview

Building enterprise-scale infrastructure using **Infrastructure as Code**, **containerization**, **automation**, and **CI/CD** practices.

## 📊 Technology Stack

- **Languages:** Python, SQL, HCL (Terraform)
- **Cloud:** AWS (VPC, EC2, RDS, S3, IAM, KMS, CloudWatch)
- **Infrastructure:** Terraform (IaC)
- **Containerization:** Docker & Docker Compose
- **CI/CD:** GitHub Actions (Phase 5 - In Progress)
- **Database:** SQL Server 2022

## 🚀 Phases

| Phase | Focus | Status |
|-------|-------|--------|
| **1** | Local Docker + SQL Server | ✅ Complete |
| **2** | Python Orchestration | ✅ Complete |
| **3** | AWS Infrastructure (VPC, EC2, S3) | ✅ Complete |
| **4** | RDS Database with Monitoring | ✅ Complete |
| **5** | Multi-Env CI/CD (GitHub Actions) | 📋 Reference |

## 🏗️ Architecture

**Three-Tier Environment Setup:**
- **Dev** (db.t3.micro, fast iteration)
- **Staging** (db.t3.micro, pre-production testing)
- **Production** (db.t3.small Multi-AZ, live environment)

All infrastructure managed via **Terraform** with **GitOps principles**.

## 📁 Project Structure

conversion-core-project/
├── python/ # Orchestration scripts
├── sql/ # Database schemas & procedures
├── terraform/ # Infrastructure as Code
│ ├── bootstrap/ # Initial AWS setup
│ ├── envs/dev/ # Dev environment
│ └── modules/ # Reusable infrastructure modules
├── docker-compose.yml # Local development environment
├── phase 2/ # Phase 2 documentation
├── phase 3/ # Phase 3 documentation
├── phase 4/ # Phase 4 documentation
├── phase 5/ # Phase 5 CI/CD reference files
└── README.md

## ⚡ Quick Start

### Local Development
```bash
docker-compose up -d
python python/run_conversion.py
```

### AWS Deployment
```bash
cd terraform/envs/dev
terraform init
terraform apply -var-file=terraform.tfvars
```

## 🔑 Key Features

✅ **Infrastructure as Code** - All AWS resources managed via Terraform  
✅ **Automated Pipelines** - Python orchestration for data processing  
✅ **Containerized** - Docker for local development & testing  
✅ **Multi-Environment** - Dev, Staging, Production setups  
✅ **Enterprise Security** - KMS encryption, IAM roles, VPC isolation  
✅ **Disaster Recovery** - Automated backups & point-in-time recovery  
✅ **Monitoring & Alerts** - CloudWatch dashboards & alarms  
✅ **Documentation** - Complete guides for each phase  

## 📚 Documentation

- **Phase 2:** Python orchestration guide
- **Phase 3:** AWS infrastructure documentation
- **Phase 4:** RDS database & monitoring setup
- **Phase 5:** CI/CD automation & GitHub Actions workflow

## 💻 Author

**Nishvi** - Cloud Engineering & AI/ML Portfolio

## 📄 License

MIT License - See LICENSE file for details

---

**Status:** Phases 1-4 complete. Phase 5 (CI/CD) in progress.

**Next Steps:** GitHub Actions integration for automated deployments.
