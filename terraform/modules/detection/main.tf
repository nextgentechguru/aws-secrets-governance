# Detection Module
# Creates AWS Config rule to detect unused secrets

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# IMPORTANT: This module assumes AWS Config is already enabled in your account
# AWS Config Recorder and Delivery Channel must be configured before deploying
# To enable Config: AWS Console > Config > Get Started OR use AWS CLI

# Create AWS Config managed rule for detecting unused secrets
resource "aws_config_config_rule" "unused_secrets" {
  name        = "secretsmanager-secret-unused"
  description = "Detects secrets that have not been accessed for ${var.unused_threshold_days} days"

  source {
    owner             = "AWS"
    source_identifier = "SECRETSMANAGER_SECRET_UNUSED"
  }

  scope {
    compliance_resource_types = ["AWS::SecretsManager::Secret"]
  }

  input_parameters = jsonencode({
    unusedForDays = tostring(var.unused_threshold_days)
  })

  tags = {
    Name      = "SecretsUnusedDetection"
    ManagedBy = "Terraform"
    Purpose   = "Detect unused secrets"
  }

  # Config evaluations run automatically when resource configuration changes
  # and on a periodic basis (24 hours by default)
}
