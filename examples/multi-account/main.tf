# Multi-Account Deployment Example
# Deploy secrets governance across AWS Organizations using StackSets

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Management account provider
provider "aws" {
  alias  = "management"
  region = var.management_account_region

  # Assumes this is run from the management account
  # or a delegated admin account for CloudFormation StackSets
}

# Deploy Config Aggregator in management account
resource "aws_config_configuration_aggregator" "organization" {
  provider = aws.management

  name = "secrets-governance-aggregator"

  organization_aggregation_source {
    all_regions = true
    role_arn    = aws_iam_role.config_aggregator.arn
  }

  depends_on = [aws_iam_role_policy_attachment.config_aggregator]
}

# IAM role for Config Aggregator
resource "aws_iam_role" "config_aggregator" {
  provider = aws.management

  name = "ConfigAggregatorRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "config.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# Attach AWS-managed policy for Config Aggregator
resource "aws_iam_role_policy_attachment" "config_aggregator" {
  provider = aws.management

  role       = aws_iam_role.config_aggregator.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSConfigRoleForOrganizations"
}

# Note: StackSet deployment requires manual steps or AWS CLI
# Terraform StackSet support is limited for AWS Organizations
# See README.md for step-by-step CloudFormation StackSets instructions

output "aggregator_arn" {
  description = "ARN of the Config Aggregator"
  value       = aws_config_configuration_aggregator.organization.arn
}

output "next_steps" {
  description = "Instructions for completing multi-account setup"
  value       = <<-EOT
    ✅ Config Aggregator deployed to management account

    Next Steps:

    1. Deploy governance infrastructure to member accounts using StackSets:

       a. Package modules as CloudFormation template:
          cd ../../
          # Convert Terraform to CloudFormation or use AWS CDK

       b. Create StackSet:
          aws cloudformation create-stack-set \
            --stack-set-name SecretsGovernance \
            --template-body file://template.yaml \
            --capabilities CAPABILITY_NAMED_IAM

       c. Deploy to all accounts:
          aws cloudformation create-stack-instances \
            --stack-set-name SecretsGovernance \
            --deployment-targets OrganizationalUnitIds=ou-xxxx-xxxxxxxx \
            --regions us-east-1 us-west-2

    2. Implement Service Control Policy for tagging enforcement:
       See: docs/multi-account-setup.md

    3. Configure centralized EventBridge in security account:
       See: docs/multi-account-setup.md#eventbridge-cross-account

    4. Monitor compliance via Config Aggregator:
       AWS Console > Config > Aggregators > secrets-governance-aggregator

    For detailed instructions, see: docs/multi-account-setup.md
  EOT
}
