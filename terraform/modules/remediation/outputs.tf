# Outputs for Remediation Module

output "role_arn" {
  description = "ARN of the SSM Automation role for secret deletion"
  value       = aws_iam_role.ssm_automation.arn
}

output "role_name" {
  description = "Name of the SSM Automation role"
  value       = aws_iam_role.ssm_automation.name
}

output "prod_recovery_window_days" {
  description = "Configured recovery window for production secrets"
  value       = var.prod_recovery_window_days
}
