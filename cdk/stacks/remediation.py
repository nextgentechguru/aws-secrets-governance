"""
Remediation Stack
Creates IAM role and automation resources for secret deletion remediation.
"""
from aws_cdk import (
    Stack,
    aws_iam as iam,
    CfnOutput,
)
from constructs import Construct
from typing import Dict, Any


class RemediationStack(Stack):
    """
    Creates IAM role for SSM Automation to delete unused secrets.
    Implements least-privilege permissions for automated remediation.
    """

    def __init__(
        self,
        scope: Construct,
        construct_id: str,
        config: Dict[str, Any],
        **kwargs
    ) -> None:
        super().__init__(scope, construct_id, **kwargs)

        prod_recovery_window = config.get("prod_recovery_window_days", 30)

        # Create IAM role for SSM Automation to assume
        # This role needs permission to delete secrets and describe them
        self.automation_role = iam.Role(
            self,
            "SSMAutomationRole",
            role_name="SecretsManagerAutomationRole",
            assumed_by=iam.ServicePrincipal("ssm.amazonaws.com"),
            description="Allows SSM Automation to delete unused Secrets Manager secrets"
        )

        # Grant least-privilege permissions for secret deletion
        # Only allows describe and delete operations, nothing else
        self.automation_role.add_to_policy(
            iam.PolicyStatement(
                effect=iam.Effect.ALLOW,
                actions=[
                    "secretsmanager:DescribeSecret",
                    "secretsmanager:DeleteSecret"
                ],
                resources=[
                    # Scope to all secrets in this account/region
                    # In production, consider narrowing this to specific secret paths
                    f"arn:aws:secretsmanager:{self.region}:{self.account}:secret:*"
                ]
            )
        )

        # Add permission to read secret tags for environment-based logic
        # This allows the automation to check if a secret is in prod environment
        self.automation_role.add_to_policy(
            iam.PolicyStatement(
                effect=iam.Effect.ALLOW,
                actions=[
                    "secretsmanager:GetResourcePolicy",
                    "secretsmanager:ListSecretVersionIds"
                ],
                resources=[
                    f"arn:aws:secretsmanager:{self.region}:{self.account}:secret:*"
                ]
            )
        )

        # Output the role ARN for use in governance stack
        CfnOutput(
            self,
            "AutomationRoleArn",
            value=self.automation_role.role_arn,
            description="IAM role ARN for SSM Automation to delete secrets",
            export_name="SecretsAutomationRoleArn"
        )

        CfnOutput(
            self,
            "ProdRecoveryWindowDays",
            value=str(prod_recovery_window),
            description="Recovery window in days for production secrets"
        )

        # Note: The actual SSM Automation document (AWSConfigRemediation-DeleteSecret)
        # is AWS-managed and doesn't need to be created. It accepts these parameters:
        # - SecretId: The ARN or name of the secret to delete
        # - ForceDeleteWithoutRecovery: true/false (should be false for prod)
        # - RecoveryWindowInDays: Number of days before permanent deletion (default 30)
        #
        # For environment-specific deletion behavior, implement custom logic in
        # EventBridge input transformer or create a custom SSM document that checks
        # the 'environment' tag before deletion.
