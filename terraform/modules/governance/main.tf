# Governance Module
# Creates EventBridge rules to orchestrate remediation based on Config compliance events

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

# Create SNS topic for compliance notifications (optional)
resource "aws_sns_topic" "compliance_notifications" {
  count = var.notification_email != "" ? 1 : 0

  name         = "secrets-compliance-notifications"
  display_name = "Secrets Manager Compliance Notifications"

  tags = {
    Name      = "SecretsComplianceNotifications"
    ManagedBy = "Terraform"
  }
}

# Subscribe email to the topic
resource "aws_sns_topic_subscription" "email" {
  count = var.notification_email != "" ? 1 : 0

  topic_arn = aws_sns_topic.compliance_notifications[0].arn
  protocol  = "email"
  endpoint  = var.notification_email
}

# Create IAM role for EventBridge to invoke SSM Automation
resource "aws_iam_role" "eventbridge_remediation" {
  name        = "SecretsGovernanceEventBridgeRole"
  description = "Allows EventBridge to trigger SSM Automation for secrets remediation"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name      = "EventBridgeRemediationRole"
    ManagedBy = "Terraform"
    Purpose   = "EventBridge to SSM Automation"
  }
}

# Policy to allow EventBridge to start SSM Automation
resource "aws_iam_role_policy" "ssm_automation" {
  name = "StartSSMAutomationPolicy"
  role = aws_iam_role.eventbridge_remediation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowStartAutomation"
        Effect = "Allow"
        Action = [
          "ssm:StartAutomationExecution"
        ]
        Resource = [
          "arn:aws:ssm:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:automation-definition/AWSConfigRemediation-DeleteSecret:*"
        ]
      },
      {
        Sid    = "AllowPassRole"
        Effect = "Allow"
        Action = [
          "iam:PassRole"
        ]
        Resource = [
          var.remediation_role_arn
        ]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ssm.amazonaws.com"
          }
        }
      }
    ]
  })
}

# Policy to allow EventBridge to publish to SNS (if configured)
resource "aws_iam_role_policy" "sns_publish" {
  count = var.notification_email != "" ? 1 : 0

  name = "PublishToSNSPolicy"
  role = aws_iam_role.eventbridge_remediation.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSNSPublish"
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = [
          aws_sns_topic.compliance_notifications[0].arn
        ]
      }
    ]
  })
}

# Create EventBridge rule that triggers on Config compliance changes
resource "aws_cloudwatch_event_rule" "config_compliance_change" {
  name        = "secrets-unused-compliance-trigger"
  description = "Triggers remediation when secrets are flagged as unused by AWS Config"

  event_pattern = jsonencode({
    source      = ["aws.config"]
    detail-type = ["Config Rules Compliance Change"]
    detail = {
      configRuleName = ["secretsmanager-secret-unused"]
      newEvaluationResult = {
        complianceType = ["NON_COMPLIANT"]
      }
    }
  })

  tags = {
    Name      = "SecretsComplianceTrigger"
    ManagedBy = "Terraform"
  }
}

# Target: SSM Automation
resource "aws_cloudwatch_event_target" "ssm_automation" {
  rule      = aws_cloudwatch_event_rule.config_compliance_change.name
  target_id = "SSMAutomation"
  arn       = "arn:aws:ssm:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:automation-definition/AWSConfigRemediation-DeleteSecret"
  role_arn  = aws_iam_role.eventbridge_remediation.arn

  input_transformer {
    input_paths = {
      resourceId = "$.detail.resourceId"
    }
    input_template = <<-EOT
    {
      "SecretId": [<resourceId>],
      "AutomationAssumeRole": ["${var.remediation_role_arn}"]
    }
    EOT
  }
}

# Target: SNS Notification (if configured)
resource "aws_cloudwatch_event_target" "sns_notification" {
  count = var.notification_email != "" ? 1 : 0

  rule      = aws_cloudwatch_event_rule.config_compliance_change.name
  target_id = "SNSNotification"
  arn       = aws_sns_topic.compliance_notifications[0].arn

  input_transformer {
    input_paths = {
      resourceId     = "$.detail.resourceId"
      configRuleName = "$.detail.configRuleName"
      account        = "$.account"
      region         = "$.region"
      time           = "$.time"
    }
    input_template = <<-EOT
    "Secret marked as non-compliant and scheduled for deletion.

    Secret ARN: <resourceId>
    Config Rule: <configRuleName>
    Account: <account>
    Region: <region>
    Time: <time>"
    EOT
  }
}
