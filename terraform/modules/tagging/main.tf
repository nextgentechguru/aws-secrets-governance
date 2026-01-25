# Tagging Enforcement Module
# Creates IAM policy to enforce required tags on Secrets Manager secrets

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Define required tags for all secrets
locals {
  required_tags = ["owner-team", "environment", "cost-center"]
}

# Create IAM policy that denies operations when required tags are missing
resource "aws_iam_policy" "secrets_tagging_enforcement" {
  name        = "SecretsManagerTaggingEnforcement"
  description = "Enforces required tags (owner-team, environment, cost-center) on Secrets Manager secrets"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenyCreateSecretWithoutRequiredTags"
        Effect = "Deny"
        Action = [
          "secretsmanager:CreateSecret"
        ]
        Resource = "*"
        Condition = {
          Null = {
            for tag in local.required_tags : "aws:RequestTag/${tag}" => "true"
          }
        }
      },
      {
        Sid    = "DenyTagResourceWithoutRequiredTags"
        Effect = "Deny"
        Action = [
          "secretsmanager:TagResource"
        ]
        Resource = "*"
        Condition = {
          Null = {
            for tag in local.required_tags : "aws:RequestTag/${tag}" => "true"
          }
        }
      },
      {
        Sid    = "DenyRemovalOfRequiredTags"
        Effect = "Deny"
        Action = [
          "secretsmanager:UntagResource"
        ]
        Resource = "*"
        Condition = {
          "ForAnyValue:StringEquals" = {
            "aws:TagKeys" = local.required_tags
          }
        }
      }
    ]
  })

  tags = {
    Name        = "SecretsTaggingEnforcement"
    ManagedBy   = "Terraform"
    Purpose     = "Enforce required tags on secrets"
  }
}

# Create an example secret with proper tags for reference
resource "aws_secretsmanager_secret" "example_tagged_secret" {
  name        = "example/properly-tagged-secret"
  description = "Example secret with all required tags for compliance"

  tags = {
    owner-team  = "platform-engineering"
    environment = "dev"
    cost-center = "engineering"
    ManagedBy   = "Terraform"
  }
}

# Create a secret version with example data
resource "aws_secretsmanager_secret_version" "example" {
  secret_id = aws_secretsmanager_secret.example_tagged_secret.id
  secret_string = jsonencode({
    username = "admin"
    password = "example-password-change-me"
  })
}
