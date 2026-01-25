"""
Tagging Enforcement Stack
Creates IAM policies to enforce required tags on Secrets Manager secrets.
"""
from aws_cdk import (
    Stack,
    aws_iam as iam,
    aws_secretsmanager as secretsmanager,
    CfnOutput,
)
from constructs import Construct
import json


class TaggingEnforcementStack(Stack):
    """
    Enforces tagging requirements for AWS Secrets Manager secrets.
    Denies creation and tagging operations when required tags are missing.
    """

    def __init__(self, scope: Construct, construct_id: str, **kwargs) -> None:
        super().__init__(scope, construct_id, **kwargs)

        # Define required tags for all secrets
        required_tags = ["owner-team", "environment", "cost-center"]

        # Create IAM policy that denies operations when required tags are missing
        # This policy should be attached to developer/service roles
        policy_document = {
            "Version": "2012-10-17",
            "Statement": [
                {
                    "Sid": "DenyCreateSecretWithoutRequiredTags",
                    "Effect": "Deny",
                    "Action": [
                        "secretsmanager:CreateSecret"
                    ],
                    "Resource": "*",
                    "Condition": {
                        "Null": {
                            f"aws:RequestTag/{tag}": "true"
                            for tag in required_tags
                        }
                    }
                },
                {
                    "Sid": "DenyTagResourceWithoutRequiredTags",
                    "Effect": "Deny",
                    "Action": [
                        "secretsmanager:TagResource"
                    ],
                    "Resource": "*",
                    "Condition": {
                        "Null": {
                            f"aws:RequestTag/{tag}": "true"
                            for tag in required_tags
                        }
                    }
                },
                {
                    "Sid": "DenyRemovalOfRequiredTags",
                    "Effect": "Deny",
                    "Action": [
                        "secretsmanager:UntagResource"
                    ],
                    "Resource": "*",
                    "Condition": {
                        "ForAnyValue:StringEquals": {
                            "aws:TagKeys": required_tags
                        }
                    }
                }
            ]
        }

        # Create the managed policy
        self.tagging_policy = iam.ManagedPolicy(
            self,
            "SecretsTaggingEnforcementPolicy",
            managed_policy_name="SecretsManagerTaggingEnforcement",
            description="Enforces required tags (owner-team, environment, cost-center) on Secrets Manager secrets",
            document=iam.PolicyDocument.from_json(policy_document)
        )

        # Create an example secret with proper tags for reference
        # This demonstrates the correct way to create a tagged secret
        example_secret = secretsmanager.Secret(
            self,
            "ExampleTaggedSecret",
            secret_name="example/properly-tagged-secret",
            description="Example secret with all required tags for compliance",
            generate_secret_string=secretsmanager.SecretStringGenerator(
                secret_string_template=json.dumps({"username": "admin"}),
                generate_string_key="password",
                exclude_punctuation=True,
            )
        )

        # Apply required tags to the example secret
        example_secret.node.default_child.tags.set_tag(
            "owner-team", "platform-engineering"
        )
        example_secret.node.default_child.tags.set_tag(
            "environment", "dev"
        )
        example_secret.node.default_child.tags.set_tag(
            "cost-center", "engineering"
        )

        # Output the policy ARN for easy reference when attaching to roles
        CfnOutput(
            self,
            "TaggingPolicyArn",
            value=self.tagging_policy.managed_policy_arn,
            description="ARN of the tagging enforcement policy - attach this to developer roles",
            export_name="SecretsTaggingEnforcementPolicyArn"
        )

        # Output required tags list
        CfnOutput(
            self,
            "RequiredTags",
            value=", ".join(required_tags),
            description="Required tags for all Secrets Manager secrets"
        )
