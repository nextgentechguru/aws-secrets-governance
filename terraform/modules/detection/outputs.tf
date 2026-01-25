# Outputs for Detection Module

output "config_rule_arn" {
  description = "ARN of the AWS Config rule detecting unused secrets"
  value       = aws_config_config_rule.unused_secrets.arn
}

output "config_rule_id" {
  description = "ID of the AWS Config rule"
  value       = aws_config_config_rule.unused_secrets.id
}

output "config_rule_name" {
  description = "Name of the AWS Config rule"
  value       = aws_config_config_rule.unused_secrets.name
}

output "unused_threshold_days" {
  description = "Configured threshold for unused detection"
  value       = var.unused_threshold_days
}
