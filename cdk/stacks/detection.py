"""
Detection Stack
Creates AWS Config rule to detect unused secrets.
"""
from aws_cdk import (
    Stack,
    aws_config as config,
    CfnOutput,
)
from constructs import Construct
from typing import Dict, Any


class DetectionStack(Stack):
    """
    Deploys AWS Config managed rule to detect unused secrets.
    Flags secrets that haven't been accessed within the configured threshold.
    """

    def __init__(
        self,
        scope: Construct,
        construct_id: str,
        config: Dict[str, Any],
        **kwargs
    ) -> None:
        super().__init__(scope, construct_id, **kwargs)

        cfg = config  # Rename to avoid shadowing aws_config module
        unused_threshold = cfg.get("unused_threshold_days", 90)

        # IMPORTANT: This stack assumes AWS Config is already enabled in your account
        # AWS Config Recorder and Delivery Channel must be configured before deploying this stack
        # To enable Config: AWS Console > Config > Get Started OR use AWS CLI

        # Create AWS Config managed rule for detecting unused secrets
        # This rule uses the AWS-managed rule identifier for Secrets Manager
        unused_secrets_rule = config.CfnConfigRule(
            self,
            "UnusedSecretsRule",
            config_rule_name="secretsmanager-secret-unused",
            description=f"Detects secrets that have not been accessed for {unused_threshold} days",
            source=config.CfnConfigRule.SourceProperty(
                owner="AWS",
                source_identifier="SECRETSMANAGER_SECRET_UNUSED"
            ),
            scope=config.CfnConfigRule.ScopeProperty(
                compliance_resource_types=["AWS::SecretsManager::Secret"]
            ),
            input_parameters={
                "unusedForDays": str(unused_threshold)
            },
            # Config evaluations run automatically when resource configuration changes
            # and on a periodic basis (24 hours by default)
        )

        # Output the Config rule name for reference in remediation workflows
        CfnOutput(
            self,
            "ConfigRuleName",
            value=unused_secrets_rule.config_rule_name,
            description="Name of the AWS Config rule detecting unused secrets",
            export_name="UnusedSecretsConfigRuleName"
        )

        CfnOutput(
            self,
            "UnusedThresholdDays",
            value=str(unused_threshold),
            description="Number of days of inactivity before a secret is flagged as unused"
        )
