# Multi-Account Setup Guide

Complete guide for deploying secrets governance across AWS Organizations.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Architecture Overview](#architecture-overview)
- [Step-by-Step Deployment](#step-by-step-deployment)
- [Config Aggregator Setup](#config-aggregator-setup)
- [StackSets Deployment](#stacksets-deployment)
- [Cross-Account EventBridge](#cross-account-eventbridge)
- [Service Control Policies](#service-control-policies)
- [Monitoring & Compliance](#monitoring--compliance)
- [Troubleshooting](#troubleshooting)

---

## Prerequisites

### AWS Organizations Requirements

- **AWS Organizations** enabled
- **All Features** mode (not just Consolidated Billing)
- **Management account** access or delegated admin
- **CloudFormation StackSets** enabled
- **Config** enabled in management account

### IAM Permissions Required

In the **management account**:
- `organizations:*`
- `cloudformation:*`
- `config:*`
- `iam:*` (for StackSet execution roles)

In **member accounts**:
- Automatic via StackSet execution role

### Recommended Account Structure

```
Organization Root (o-xxxxxxxxxx)
├── Management Account (111111111111)
│   └── Config Aggregator
│   └── SCPs
│
├── Security OU (ou-xxxx-11111111)
│   └── Security Account (222222222222)
│       └── Centralized EventBridge
│       └── SNS Notifications
│       └── Audit Logs
│
├── Production OU (ou-xxxx-22222222)
│   ├── Prod Account 1 (333333333333)
│   │   └── Detection + Remediation
│   └── Prod Account 2 (444444444444)
│       └── Detection + Remediation
│
└── Non-Production OU (ou-xxxx-33333333)
    ├── Dev Account (555555555555)
    │   └── Detection + Remediation
    └── Sandbox Account (666666666666)
        └── Detection + Remediation
```

---

## Architecture Overview

### Centralized vs. Distributed

| Component | Centralized | Distributed |
|-----------|-------------|-------------|
| **Config Aggregator** | Management Account | N/A |
| **Config Rules** | N/A | Each member account |
| **EventBridge** | Security Account (optional) | Each member account |
| **SNS Notifications** | Security Account | N/A |
| **SSM Automation Roles** | N/A | Each member account |

### Data Flow (Multi-Account)

```
Member Account 1                    Management Account
┌──────────────────┐               ┌──────────────────┐
│ Config Rule      │──────┐        │                  │
│ (Unused Secrets) │      │        │  Config          │
└──────────────────┘      │        │  Aggregator      │
                          ├───────▶│                  │
Member Account 2          │        │  (Org-wide       │
┌──────────────────┐      │        │   Compliance)    │
│ Config Rule      │──────┘        │                  │
│ (Unused Secrets) │               └──────────────────┘
└──────────────────┘
       │
       │ Compliance Event
       │
       ▼
┌──────────────────┐               ┌──────────────────┐
│  EventBridge     │──────────────▶│  Security Acct   │
│                  │ (Optional)    │  EventBridge Bus │
│  Local or        │               │                  │
│  Cross-Account   │               │  SNS, Logging    │
└──────────────────┘               └──────────────────┘
       │
       │ Trigger
       ▼
┌──────────────────┐
│ SSM Automation   │
│ (Delete Secret)  │
└──────────────────┘
```

---

## Step-by-Step Deployment

### Phase 1: Enable Config in Management Account

```bash
# Set management account credentials
export AWS_PROFILE=management-account
export AWS_REGION=us-east-1

# Create S3 bucket for Config snapshots (if not exists)
aws s3 mb s3://config-snapshots-111111111111-us-east-1

# Enable Config
aws configservice put-configuration-recorder \
  --configuration-recorder name=default,roleARN=arn:aws:iam::111111111111:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig \
  --recording-group allSupported=true,includeGlobalResourceTypes=true

aws configservice put-delivery-channel \
  --delivery-channel name=default,s3BucketName=config-snapshots-111111111111-us-east-1

aws configservice start-configuration-recorder \
  --configuration-recorder-name default
```

---

### Phase 2: Deploy Config Aggregator

**Option A: Using Terraform (from this repo)**

```bash
cd examples/multi-account
terraform init
terraform apply
```

**Option B: Using AWS CLI**

```bash
# Create IAM role for aggregator
aws iam create-role \
  --role-name ConfigAggregatorRole \
  --assume-role-policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Principal": {"Service": "config.amazonaws.com"},
      "Action": "sts:AssumeRole"
    }]
  }'

# Attach managed policy
aws iam attach-role-policy \
  --role-name ConfigAggregatorRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSConfigRoleForOrganizations

# Create aggregator
aws configservice put-configuration-aggregator \
  --configuration-aggregator-name secrets-governance-aggregator \
  --organization-aggregation-source '{
    "RoleArn": "arn:aws:iam::111111111111:role/ConfigAggregatorRole",
    "AllAwsRegions": true
  }'
```

**Verify**:
```bash
aws configservice describe-configuration-aggregators
```

---

### Phase 3: Enable Config in All Member Accounts

**Using CloudFormation StackSets**:

```bash
# Download AWS-provided template
curl -o enable-config.yaml \
  https://s3.amazonaws.com/cloudformation-stackset-sample-templates-us-east-1/EnableAWSConfig.yml

# Create StackSet
aws cloudformation create-stack-set \
  --stack-set-name EnableAWSConfig \
  --template-body file://enable-config.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --parameters \
    ParameterKey=AllSupported,ParameterValue=true \
    ParameterKey=IncludeGlobalResourceTypes,ParameterValue=true \
    ParameterKey=ResourceTypes,ParameterValue="" \
    ParameterKey=DeliveryChannelName,ParameterValue=default \
    ParameterKey=Frequency,ParameterValue=24hours

# Deploy to all accounts in an OU
aws cloudformation create-stack-instances \
  --stack-set-name EnableAWSConfig \
  --deployment-targets OrganizationalUnitIds=ou-xxxx-22222222,ou-xxxx-33333333 \
  --regions us-east-1 us-west-2 \
  --operation-preferences MaxConcurrentPercentage=100

# Monitor deployment
aws cloudformation list-stack-instances \
  --stack-set-name EnableAWSConfig \
  --query 'Summaries[*].[StackSetId,Account,Region,Status]' \
  --output table
```

**Wait for SUCCEEDED status** before proceeding.

---

## StackSets Deployment

### Prerequisites: StackSet Execution Roles

StackSets require these roles:

**Management Account**:
- `AWSCloudFormationStackSetAdministrationRole`

**Member Accounts**:
- `AWSCloudFormationStackSetExecutionRole`

**Create if missing**:

```bash
# In management account
aws cloudformation create-stack \
  --stack-name StackSetAdminRole \
  --template-url https://s3.amazonaws.com/cloudformation-stackset-sample-templates-us-east-1/AWSCloudFormationStackSetAdministrationRole.yml \
  --capabilities CAPABILITY_NAMED_IAM

# In each member account (or use StackSets)
aws cloudformation create-stack \
  --stack-name StackSetExecutionRole \
  --template-url https://s3.amazonaws.com/cloudformation-stackset-sample-templates-us-east-1/AWSCloudFormationStackSetExecutionRole.yml \
  --parameters ParameterKey=AdministratorAccountId,ParameterValue=111111111111 \
  --capabilities CAPABILITY_NAMED_IAM
```

---

### Deploy Secrets Governance via StackSets

**Option 1: CDK**

The CDK approach requires deploying stacks individually to each account:

```bash
# For each member account
for account in 333333333333 444444444444 555555555555; do
  aws sts assume-role \
    --role-arn arn:aws:iam::$account:role/OrganizationAccountAccessRole \
    --role-session-name secrets-governance-deploy \
    --profile management-account \
    > /tmp/creds-$account.json

  export AWS_ACCESS_KEY_ID=$(cat /tmp/creds-$account.json | jq -r '.Credentials.AccessKeyId')
  export AWS_SECRET_ACCESS_KEY=$(cat /tmp/creds-$account.json | jq -r '.Credentials.SecretAccessKey')
  export AWS_SESSION_TOKEN=$(cat /tmp/creds-$account.json | jq -r '.Credentials.SessionToken')

  cd cdk
  cdk deploy --all --require-approval never

  unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
done
```

**Option 2: Terraform + Terragrunt (Multi-Account)**

Use Terragrunt to deploy Terraform to multiple accounts:

```hcl
# terragrunt.hcl
terraform {
  source = "../..//terraform"
}

remote_state {
  backend = "s3"
  config = {
    bucket = "terraform-state-${get_aws_account_id()}"
    key    = "secrets-governance/terraform.tfstate"
    region = "us-east-1"
  }
}
```

**Option 3: Manual StackSet Creation**

Convert the Terraform modules to CloudFormation templates or use AWS CDK to generate CloudFormation, then deploy via StackSets.

---

## Cross-Account EventBridge

### Centralized Event Bus Architecture

Advantages:
- Single pane of glass for all compliance events
- Centralized SNS notifications
- Easier audit trail

Setup:

#### Step 1: Create Event Bus in Security Account

```bash
# In security account (222222222222)
export AWS_PROFILE=security-account

aws events create-event-bus \
  --name secrets-governance-central
```

#### Step 2: Grant Member Accounts Permission

```bash
# Create resource policy allowing member accounts to publish
aws events put-permission \
  --event-bus-name secrets-governance-central \
  --action events:PutEvents \
  --principal "*" \
  --statement-id AllowMemberAccountsToPublish \
  --condition '{
    "Type": "StringEquals",
    "Key": "aws:PrincipalOrgID",
    "Value": "o-xxxxxxxxxx"
  }'
```

#### Step 3: Create Rules in Member Accounts to Forward Events

```bash
# In each member account
export AWS_PROFILE=member-account-1

aws events put-rule \
  --name forward-config-compliance-events \
  --event-pattern '{
    "source": ["aws.config"],
    "detail-type": ["Config Rules Compliance Change"],
    "detail": {
      "configRuleName": ["secretsmanager-secret-unused"],
      "newEvaluationResult": {"complianceType": ["NON_COMPLIANT"]}
    }
  }'

# Add target: central event bus in security account
aws events put-targets \
  --rule forward-config-compliance-events \
  --targets "Id"="1","Arn"="arn:aws:events:us-east-1:222222222222:event-bus/secrets-governance-central"
```

#### Step 4: Create Remediation Rules in Security Account

```bash
# In security account
export AWS_PROFILE=security-account

aws events put-rule \
  --event-bus-name secrets-governance-central \
  --name trigger-cross-account-remediation \
  --event-pattern '{
    "source": ["aws.config"],
    "detail-type": ["Config Rules Compliance Change"]
  }'

# Add target: Lambda for cross-account SSM invocation
# (Lambda assumes role in target account to trigger SSM)
aws events put-targets \
  --rule trigger-cross-account-remediation \
  --event-bus-name secrets-governance-central \
  --targets file://cross-account-lambda-target.json
```

**Lambda function** (in security account):
```python
import boto3

def lambda_handler(event, context):
    account_id = event['account']
    secret_id = event['detail']['resourceId']

    # Assume role in target account
    sts = boto3.client('sts')
    assumed = sts.assume_role(
        RoleArn=f'arn:aws:iam::{account_id}:role/CrossAccountRemediationRole',
        RoleSessionName='secrets-remediation'
    )

    # Create SSM client with assumed credentials
    ssm = boto3.client(
        'ssm',
        region_name=event['region'],
        aws_access_key_id=assumed['Credentials']['AccessKeyId'],
        aws_secret_access_key=assumed['Credentials']['SecretAccessKey'],
        aws_session_token=assumed['Credentials']['SessionToken']
    )

    # Start automation
    ssm.start_automation_execution(
        DocumentName='AWSConfigRemediation-DeleteSecret',
        Parameters={
            'SecretId': [secret_id],
            'AutomationAssumeRole': [f'arn:aws:iam::{account_id}:role/SecretsManagerAutomationRole']
        }
    )
```

---

## Service Control Policies

### SCP for Org-Wide Tagging Enforcement

**Purpose**: Enforce tagging even for admin roles, across all accounts.

**SCP Definition**:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyUntaggedSecretsCreation",
      "Effect": "Deny",
      "Action": [
        "secretsmanager:CreateSecret"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/owner-team": "true"
        }
      }
    },
    {
      "Sid": "DenyUntaggedSecretsCreation2",
      "Effect": "Deny",
      "Action": [
        "secretsmanager:CreateSecret"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/environment": "true"
        }
      }
    },
    {
      "Sid": "DenyUntaggedSecretsCreation3",
      "Effect": "Deny",
      "Action": [
        "secretsmanager:CreateSecret"
      ],
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/cost-center": "true"
        }
      }
    },
    {
      "Sid": "PreventRequiredTagRemoval",
      "Effect": "Deny",
      "Action": [
        "secretsmanager:UntagResource"
      ],
      "Resource": "*",
      "Condition": {
        "ForAnyValue:StringEquals": {
          "aws:TagKeys": ["owner-team", "environment", "cost-center"]
        }
      }
    }
  ]
}
```

**Deploy SCP**:

```bash
# Create the policy
aws organizations create-policy \
  --content file://scp-secrets-tagging.json \
  --description "Enforce required tags on Secrets Manager secrets" \
  --name SecretsTaggingEnforcement \
  --type SERVICE_CONTROL_POLICY

# Attach to the root (applies to all accounts)
POLICY_ID=$(aws organizations list-policies --filter SERVICE_CONTROL_POLICY --query 'Policies[?Name==`SecretsTaggingEnforcement`].Id' --output text)
ROOT_ID=$(aws organizations list-roots --query 'Roots[0].Id' --output text)

aws organizations attach-policy \
  --policy-id $POLICY_ID \
  --target-id $ROOT_ID
```

**Testing**:

```bash
# This should fail with AccessDenied
aws secretsmanager create-secret \
  --name test/untagged-secret \
  --secret-string "test"

# This should succeed
aws secretsmanager create-secret \
  --name test/tagged-secret \
  --secret-string "test" \
  --tags Key=owner-team,Value=platform Key=environment,Value=dev Key=cost-center,Value=eng
```

---

## Monitoring & Compliance

### View Org-Wide Compliance Dashboard

```bash
# Get aggregated compliance summary
aws configservice describe-aggregate-compliance-by-config-rules \
  --configuration-aggregator-name secrets-governance-aggregator \
  --query 'AggregateComplianceByConfigRules[?ConfigRuleName==`secretsmanager-secret-unused`]'
```

### Export Compliance Report

```bash
# Get all non-compliant secrets across organization
aws configservice get-aggregate-compliance-details-by-config-rule \
  --configuration-aggregator-name secrets-governance-aggregator \
  --config-rule-name secretsmanager-secret-unused \
  --compliance-type NON_COMPLIANT \
  --query 'AggregateEvaluationResults[*].[AccountId,AwsRegion,EvaluationResultIdentifier.EvaluationResultQualifier.ResourceId,ResultRecordedTime]' \
  --output table > non-compliant-secrets.txt
```

### Create CloudWatch Dashboard

Deploy a centralized dashboard in the security account:

```python
# dashboard.py
import boto3

cloudwatch = boto3.client('cloudwatch', region_name='us-east-1')

dashboard_body = {
    "widgets": [
        {
            "type": "metric",
            "properties": {
                "metrics": [
                    ["AWS/Config", "ComplianceScore", {"stat": "Average"}]
                ],
                "period": 300,
                "stat": "Average",
                "region": "us-east-1",
                "title": "Secrets Compliance Score"
            }
        }
    ]
}

cloudwatch.put_dashboard(
    DashboardName='SecretsGovernanceOrgWide',
    DashboardBody=json.dumps(dashboard_body)
)
```

---

## Troubleshooting

### Config Aggregator Shows No Data

**Symptoms**: Aggregator created but no compliance data visible

**Causes**:
1. Config not enabled in member accounts
2. Aggregator role missing permissions
3. Initial aggregation still in progress (wait 15 min)

**Solutions**:
```bash
# Verify Config is running in member accounts
aws configservice describe-configuration-recorder-status \
  --profile member-account-1

# Check aggregator authorization
aws configservice describe-aggregation-authorizations \
  --profile member-account-1
```

### StackSet Deployment Stuck

**Symptoms**: Stack instances in `OUTDATED` status

**Solutions**:
```bash
# Update stack instances
aws cloudformation update-stack-instances \
  --stack-set-name SecretsGovernance \
  --accounts 333333333333 \
  --regions us-east-1 \
  --operation-preferences MaxConcurrentPercentage=100
```

### Cross-Account EventBridge Not Triggering

**Symptoms**: Events published but not received in central bus

**Solutions**:
1. Verify event bus resource policy allows PutEvents from org
2. Check event pattern matches exactly
3. Enable CloudWatch Logs on the rule for debugging

```bash
# Test event publishing
aws events put-events \
  --entries '[{
    "Source": "test.source",
    "DetailType": "Test Event",
    "Detail": "{\"test\": \"data\"}"
  }]' \
  --endpoint-url https://events.us-east-1.amazonaws.com \
  --region us-east-1
```

### SCP Blocking All Secret Creation

**Symptoms**: Even tagged secrets fail to create

**Solutions**:
1. Check for conflicting SCPs higher in the tree
2. Verify tag key spelling (case-sensitive: `owner-team` not `Owner-Team`)
3. Temporarily detach SCP to test: `aws organizations detach-policy --policy-id p-xxx --target-id ou-xxx`

---

## Cost Optimization for Multi-Account

### Per-Account Costs

- Config rules: $2/rule/region/month
- Config recording: ~$0.003/configuration item
- EventBridge: Free (up to 14M events/month)
- S3 (Config snapshots): ~$0.10/account/month

### Total for 10 Accounts

- Config: 10 accounts × $2 = **$20/month**
- S3: 10 accounts × $0.10 = **$1/month**
- **Total: ~$21/month**

### Savings at Scale

If each account has 100 unused secrets deleted:
- Savings: 10 accounts × 100 secrets × $0.40 = **$400/month**
- **Net savings: $379/month** ($4,548/year)

---

## References

- [AWS Organizations](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_introduction.html)
- [CloudFormation StackSets](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/what-is-cfnstacksets.html)
- [Config Aggregators](https://docs.aws.amazon.com/config/latest/developerguide/aggregate-data.html)
- [Cross-Account EventBridge](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-cross-account.html)
- [Service Control Policies](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html)
