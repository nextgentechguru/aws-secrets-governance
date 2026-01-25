# Root Terraform Configuration
# AWS Secrets Governance - Main deployment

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
  # Configure AWS provider with your region
  # You can override this via AWS_REGION environment variable or terraform.tfvars
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "SecretsGovernance"
      ManagedBy = "Terraform"
    }
  }
}

# Module: Tagging Enforcement
# Prevents untagged secrets from being created
module "tagging" {
  source = "./modules/tagging"
}

# Module: Detection
# AWS Config rule to detect unused secrets
module "detection" {
  source = "./modules/detection"

  unused_threshold_days = var.unused_threshold_days
}

# Module: Remediation
# IAM role for SSM Automation to delete secrets
module "remediation" {
  source = "./modules/remediation"

  prod_recovery_window_days = var.prod_recovery_window_days
}

# Module: Governance
# EventBridge orchestration for automated remediation
module "governance" {
  source = "./modules/governance"

  remediation_role_arn = module.remediation.role_arn
  notification_email   = var.notification_email
}
