# Outputs for AWS Secrets Governance

# Tagging Module Outputs
output "tagging_policy_arn" {
  description = "ARN of the tagging enforcement policy - attach this to developer roles"
  value       = module.tagging.policy_arn
}

output "required_tags" {
  description = "List of required tags for all Secrets Manager secrets"
  value       = module.tagging.required_tags
}

# Detection Module Outputs
output "config_rule_name" {
  description = "Name of the AWS Config rule detecting unused secrets"
  value       = module.detection.config_rule_name
}

output "config_rule_arn" {
  description = "ARN of the AWS Config rule"
  value       = module.detection.config_rule_arn
}

# Remediation Module Outputs
output "automation_role_arn" {
  description = "ARN of the SSM Automation role for secret deletion"
  value       = module.remediation.role_arn
}

output "automation_role_name" {
  description = "Name of the SSM Automation role"
  value       = module.remediation.role_name
}

# Governance Module Outputs
output "eventbridge_rule_arn" {
  description = "ARN of the EventBridge rule for Config compliance changes"
  value       = module.governance.eventbridge_rule_arn
}

output "eventbridge_role_arn" {
  description = "ARN of the IAM role used by EventBridge"
  value       = module.governance.eventbridge_role_arn
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic for notifications (if enabled)"
  value       = module.governance.sns_topic_arn
}

# Configuration Summary
output "configuration_summary" {
  description = "Summary of the deployed configuration"
  value = {
    unused_threshold_days      = var.unused_threshold_days
    prod_recovery_window_days  = var.prod_recovery_window_days
    notifications_enabled      = var.notification_email != ""
  }
}
