# Single Account Deployment Example
# Deploy all secrets governance components to a single AWS account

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
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "SecretsGovernance"
      Environment = "Production"
      ManagedBy   = "Terraform"
      DeployedBy  = "SingleAccountExample"
    }
  }
}

# Deploy tagging enforcement module
module "tagging" {
  source = "../../terraform/modules/tagging"
}

# Deploy detection module
module "detection" {
  source = "../../terraform/modules/detection"

  unused_threshold_days = var.unused_threshold_days
}

# Deploy remediation module
module "remediation" {
  source = "../../terraform/modules/remediation"

  prod_recovery_window_days = var.prod_recovery_window_days
}

# Deploy governance module
module "governance" {
  source = "../../terraform/modules/governance"

  remediation_role_arn = module.remediation.role_arn
  notification_email   = var.notification_email
}

# Outputs
output "setup_complete" {
  description = "Confirmation message with next steps"
  value       = <<-EOT
    ✅ Secrets Governance deployed successfully!

    Next Steps:
    1. Attach the tagging policy to developer roles:
       Policy ARN: ${module.tagging.policy_arn}

    2. Ensure AWS Config is enabled:
       - Go to AWS Console > Config > Get Started
       - Or use: aws configservice put-configuration-recorder

    3. Test the workflow:
       - Create a test secret with required tags
       - Wait 90+ days or manually mark as NON_COMPLIANT in Config
       - Verify EventBridge triggers SSM Automation

    4. Monitor compliance:
       - Config Rule: ${module.detection.config_rule_name}
       - EventBridge Rule: ${module.governance.eventbridge_rule_arn}

    Required Tags: ${join(", ", module.tagging.required_tags)}
    Unused Threshold: ${var.unused_threshold_days} days
    Prod Recovery Window: ${var.prod_recovery_window_days} days
    Notifications: ${var.notification_email != "" ? "Enabled" : "Disabled"}
  EOT
}

output "tagging_policy_arn" {
  description = "ARN of the tagging enforcement policy"
  value       = module.tagging.policy_arn
}

output "config_rule_name" {
  description = "Name of the Config rule"
  value       = module.detection.config_rule_name
}

output "automation_role_arn" {
  description = "ARN of the SSM Automation role"
  value       = module.remediation.role_arn
}
