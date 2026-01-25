# Outputs for Governance Module

output "eventbridge_rule_arn" {
  description = "ARN of the EventBridge rule for Config compliance changes"
  value       = aws_cloudwatch_event_rule.config_compliance_change.arn
}

output "eventbridge_role_arn" {
  description = "ARN of the IAM role used by EventBridge to trigger remediation"
  value       = aws_iam_role.eventbridge_remediation.arn
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic for compliance notifications (if enabled)"
  value       = var.notification_email != "" ? aws_sns_topic.compliance_notifications[0].arn : null
}
