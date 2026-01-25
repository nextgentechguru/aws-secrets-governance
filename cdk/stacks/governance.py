"""
Governance Stack
Creates EventBridge rules to orchestrate remediation based on Config compliance events.
"""
from aws_cdk import (
    Stack,
    aws_events as events,
    aws_events_targets as targets,
    aws_iam as iam,
    aws_sns as sns,
    aws_sns_subscriptions as subscriptions,
    CfnOutput,
)
from constructs import Construct
from typing import Dict, Any


class GovernanceStack(Stack):
    """
    Orchestrates governance workflows using EventBridge.
    Triggers SSM Automation when Config detects non-compliant secrets.
    """

    def __init__(
        self,
        scope: Construct,
        construct_id: str,
        config: Dict[str, Any],
        remediation_role: iam.IRole,
        **kwargs
    ) -> None:
        super().__init__(scope, construct_id, **kwargs)

        notification_email = config.get("notification_email", "")

        # Create SNS topic for compliance notifications (optional)
        notification_topic = None
        if notification_email:
            notification_topic = sns.Topic(
                self,
                "ComplianceNotificationTopic",
                display_name="Secrets Manager Compliance Notifications",
                topic_name="secrets-compliance-notifications"
            )

            # Subscribe email to the topic
            notification_topic.add_subscription(
                subscriptions.EmailSubscription(notification_email)
            )

            CfnOutput(
                self,
                "NotificationTopicArn",
                value=notification_topic.topic_arn,
                description="SNS topic for compliance notifications"
            )

        # Create IAM role for EventBridge to invoke SSM Automation
        eventbridge_role = iam.Role(
            self,
            "EventBridgeRemediationRole",
            role_name="SecretsGovernanceEventBridgeRole",
            assumed_by=iam.ServicePrincipal("events.amazonaws.com"),
            description="Allows EventBridge to trigger SSM Automation for secrets remediation"
        )

        # Grant permission to start SSM Automation
        eventbridge_role.add_to_policy(
            iam.PolicyStatement(
                effect=iam.Effect.ALLOW,
                actions=[
                    "ssm:StartAutomationExecution"
                ],
                resources=[
                    # AWS-managed SSM document for deleting secrets
                    f"arn:aws:ssm:{self.region}:{self.account}:automation-definition/AWSConfigRemediation-DeleteSecret:*"
                ]
            )
        )

        # Grant permission to pass the remediation role to SSM
        eventbridge_role.add_to_policy(
            iam.PolicyStatement(
                effect=iam.Effect.ALLOW,
                actions=["iam:PassRole"],
                resources=[remediation_role.role_arn],
                conditions={
                    "StringEquals": {
                        "iam:PassedToService": "ssm.amazonaws.com"
                    }
                }
            )
        )

        # If SNS is configured, grant publish permission
        if notification_topic:
            notification_topic.grant_publish(eventbridge_role)

        # Create EventBridge rule that triggers on Config compliance changes
        # This rule specifically watches for secrets becoming non-compliant
        compliance_rule = events.Rule(
            self,
            "ConfigComplianceChangeRule",
            rule_name="secrets-unused-compliance-trigger",
            description="Triggers remediation when secrets are flagged as unused by AWS Config",
            event_pattern=events.EventPattern(
                source=["aws.config"],
                detail_type=["Config Rules Compliance Change"],
                detail={
                    "configRuleName": ["secretsmanager-secret-unused"],
                    "newEvaluationResult": {
                        "complianceType": ["NON_COMPLIANT"]
                    }
                }
            )
        )

        # Add SSM Automation as target
        # The automation will receive the secret ID from the Config event
        compliance_rule.add_target(
            targets.AwsApi(
                service="SSM",
                action="startAutomationExecution",
                parameters={
                    "DocumentName": "AWSConfigRemediation-DeleteSecret",
                    "Parameters": {
                        # Extract secret ARN from the Config compliance event
                        "SecretId": events.EventField.from_path("$.detail.resourceId"),
                        "AutomationAssumeRole": [remediation_role.role_arn]
                    }
                },
                role=eventbridge_role
            )
        )

        # Add SNS notification target if configured
        if notification_topic:
            compliance_rule.add_target(
                targets.SnsTopic(
                    notification_topic,
                    message=events.RuleTargetInput.from_text(
                        f"Secret marked as non-compliant and scheduled for deletion.\n\n"
                        f"Secret ARN: {events.EventField.from_path('$.detail.resourceId')}\n"
                        f"Config Rule: {events.EventField.from_path('$.detail.configRuleName')}\n"
                        f"Account: {events.EventField.from_path('$.account')}\n"
                        f"Region: {events.EventField.from_path('$.region')}\n"
                        f"Time: {events.EventField.from_path('$.time')}"
                    )
                )
            )

        # Output the EventBridge rule ARN
        CfnOutput(
            self,
            "ComplianceRuleArn",
            value=compliance_rule.rule_arn,
            description="EventBridge rule ARN for Config compliance changes"
        )

        CfnOutput(
            self,
            "EventBridgeRoleArn",
            value=eventbridge_role.role_arn,
            description="IAM role used by EventBridge to trigger remediation"
        )
