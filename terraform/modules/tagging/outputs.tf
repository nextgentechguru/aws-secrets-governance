# Outputs for Tagging Enforcement Module

output "policy_arn" {
  description = "ARN of the tagging enforcement policy - attach this to developer roles"
  value       = aws_iam_policy.secrets_tagging_enforcement.arn
}

output "policy_id" {
  description = "ID of the tagging enforcement policy"
  value       = aws_iam_policy.secrets_tagging_enforcement.id
}

output "policy_name" {
  description = "Name of the tagging enforcement policy"
  value       = aws_iam_policy.secrets_tagging_enforcement.name
}

output "required_tags" {
  description = "List of required tags for all Secrets Manager secrets"
  value       = ["owner-team", "environment", "cost-center"]
}
