# Remediation Module
# Creates IAM role for SSM Automation to delete unused secrets

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Create IAM role for SSM Automation to assume
resource "aws_iam_role" "ssm_automation" {
  name        = "SecretsManagerAutomationRole"
  description = "Allows SSM Automation to delete unused Secrets Manager secrets"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ssm.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name      = "SecretsAutomationRole"
    ManagedBy = "Terraform"
    Purpose   = "SSM Automation for secrets deletion"
  }
}

# Least-privilege policy for secret deletion
resource "aws_iam_role_policy" "secrets_deletion" {
  name = "SecretsManagerDeletionPolicy"
  role = aws_iam_role.ssm_automation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSecretDeletion"
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:DeleteSecret"
        ]
        Resource = "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:*"
      },
      {
        Sid    = "AllowSecretMetadataRead"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetResourcePolicy",
          "secretsmanager:ListSecretVersionIds"
        ]
        Resource = "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:*"
      }
    ]
  })
}

# Note: The actual SSM Automation document (AWSConfigRemediation-DeleteSecret)
# is AWS-managed and doesn't need to be created. It accepts these parameters:
# - SecretId: The ARN or name of the secret to delete
# - ForceDeleteWithoutRecovery: true/false (should be false for prod)
# - RecoveryWindowInDays: Number of days before permanent deletion (default 30)
