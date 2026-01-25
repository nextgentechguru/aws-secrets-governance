#!/usr/bin/env python3
"""
AWS Secrets Governance - CDK Application
Deploys infrastructure for automated secret lifecycle management.
"""
import aws_cdk as cdk
from stacks.tagging_enforcement import TaggingEnforcementStack
from stacks.detection import DetectionStack
from stacks.governance import GovernanceStack
from stacks.remediation import RemediationStack


app = cdk.App()

# Get configuration from cdk.json context
# These can be overridden via --context CLI flags or cdk.context.json
config = {
    "unused_threshold_days": app.node.try_get_context("unused_threshold_days") or 90,
    "prod_recovery_window_days": app.node.try_get_context("prod_recovery_window_days") or 30,
    "notification_email": app.node.try_get_context("notification_email") or ""
}

# Deploy stacks in logical order
# Stack 1: Tagging Enforcement - Prevents untagged secrets from being created
tagging = TaggingEnforcementStack(
    app,
    "SecretsTaggingEnforcement",
    description="Enforces required tags on Secrets Manager secrets"
)

# Stack 2: Detection - AWS Config rule to detect unused secrets
detection = DetectionStack(
    app,
    "SecretsDetection",
    config=config,
    description=f"Detects secrets unused for {config['unused_threshold_days']} days"
)

# Stack 3: Remediation - IAM role for SSM Automation to delete secrets
remediation = RemediationStack(
    app,
    "SecretsRemediation",
    config=config,
    description="Automation role for deleting unused secrets"
)

# Stack 4: Governance - EventBridge orchestration
governance = GovernanceStack(
    app,
    "SecretsGovernance",
    config=config,
    remediation_role=remediation.automation_role,
    description="EventBridge rules for secrets governance workflows"
)

# Add dependencies to ensure proper deployment order
detection.add_dependency(tagging)
remediation.add_dependency(detection)
governance.add_dependency(remediation)

# Add stack-level tags for all resources
for stack in [tagging, detection, remediation, governance]:
    cdk.Tags.of(stack).add("Project", "SecretsGovernance")
    cdk.Tags.of(stack).add("ManagedBy", "CDK")

app.synth()
