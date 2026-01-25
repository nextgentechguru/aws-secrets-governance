# Multi-Account Deployment

Deploy secrets governance across AWS Organizations using Config Aggregator and CloudFormation StackSets.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                   MANAGEMENT ACCOUNT                        │
│  - Config Aggregator (org-wide visibility)                 │
│  - SCPs for tagging enforcement                            │
└─────────────────────────────────────────────────────────────┘
                           │
                           │ Aggregates compliance data
                           │
        ┌──────────────────┴──────────────────┐
        │                                      │
┌───────▼──────────┐                 ┌────────▼────────┐
│  MEMBER ACCOUNT  │                 │ SECURITY ACCOUNT│
│  - Detection     │                 │ - EventBridge   │
│  - Tagging       │    ...          │ - Notifications │
│                  │                 │ - Audit Trail   │
└──────────────────┘                 └─────────────────┘
```

## Prerequisites

1. **AWS Organizations** enabled
2. **Management account** access
3. **Delegated admin** for Config (optional but recommended)
4. **CloudFormation StackSets** enabled
5. **Service Control Policies** enabled (for tagging enforcement)

## Deployment Steps

### Step 1: Deploy Config Aggregator

Deploy the aggregator to the management account:

```bash
cd examples/multi-account

# Configure management account credentials
export AWS_PROFILE=management-account

# Deploy
terraform init
terraform apply
```

### Step 2: Enable Config in All Accounts

Use StackSets to enable AWS Config across the organization:

```bash
# Enable Config via StackSets
aws cloudformation create-stack-set \
  --stack-set-name EnableAWSConfig \
  --template-url https://s3.amazonaws.com/cloudformation-stackset-sample-templates-us-east-1/EnableAWSConfig.yml \
  --capabilities CAPABILITY_NAMED_IAM \
  --parameters ParameterKey=AllSupported,ParameterValue=true

# Deploy to all accounts in an OU
aws cloudformation create-stack-instances \
  --stack-set-name EnableAWSConfig \
  --deployment-targets OrganizationalUnitIds=ou-xxxx-xxxxxxxx \
  --regions us-east-1
```

### Step 3: Deploy Governance Infrastructure

Option A: Using CDK (Recommended)

```bash
cd ../../cdk

# Deploy to all accounts via CDK Pipelines or StackSets
cdk deploy --all --profile <account-profile>
```

Option B: Using CloudFormation StackSets

Convert Terraform modules to CloudFormation or manually create StackSets for each component.

### Step 4: Implement SCPs for Tagging

Apply Service Control Policy to enforce tagging org-wide:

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
    }
  ]
}
```

Apply the SCP:

```bash
# Create the policy
aws organizations create-policy \
  --content file://scp-secrets-tagging.json \
  --description "Enforce tagging on Secrets Manager" \
  --name SecretsTaggingEnforcement \
  --type SERVICE_CONTROL_POLICY

# Attach to root or specific OUs
aws organizations attach-policy \
  --policy-id p-xxxxxxxx \
  --target-id r-xxxx
```

### Step 5: Centralize EventBridge (Optional)

For centralized governance, route all Config events to a security account:

1. Create EventBridge rule in each member account
2. Set target as cross-account event bus in security account
3. Process all events centrally

See [docs/multi-account-setup.md](../../docs/multi-account-setup.md#centralized-eventbridge) for details.

## Monitoring Org-Wide Compliance

### View Aggregated Compliance

```bash
# List non-compliant secrets across all accounts
aws configservice describe-aggregate-compliance-by-config-rules \
  --configuration-aggregator-name secrets-governance-aggregator \
  --filters '{"ConfigRuleName":"secretsmanager-secret-unused","ComplianceType":"NON_COMPLIANT"}'
```

### Query Specific Account Compliance

```bash
# Get compliance for a specific account
aws configservice get-aggregate-config-rule-compliance-summary \
  --configuration-aggregator-name secrets-governance-aggregator \
  --filters '{"AccountId":"123456789012"}'
```

## Best Practices

### 1. Use Delegated Administrator

Instead of using the management account, delegate Config to a security account:

```bash
aws organizations register-delegated-administrator \
  --account-id 123456789012 \
  --service-principal config.amazonaws.com
```

### 2. Implement Least Privilege

- Use separate roles for each component
- Scope policies to specific OUs when possible
- Enable CloudTrail for audit

### 3. Staged Rollout

1. **Pilot**: Deploy to 1-2 dev accounts
2. **Non-Prod**: Roll out to all non-prod OUs
3. **Production**: Deploy to prod accounts after validation

### 4. Exception Handling

Use governance tags for exceptions:

```bash
# Exempt a secret until date
aws secretsmanager tag-resource \
  --secret-id prod/critical-secret \
  --tags Key=cleanup-exempt-until,Value=2026-12-31
```

## Cost Considerations

Per account costs:

- Config rules: $2/rule/month × N accounts
- Config recording: $0.003/configuration item
- S3 storage for Config snapshots: ~$0.10/month

**Example**: 10 accounts × $2 = **$20/month** for Config rules

Benefits:
- Automated cleanup saving $0.40/secret/month
- Reduced attack surface (priceless)

## Troubleshooting

### StackSet Deployment Failures

**Issue**: Stack instances fail to create

**Solutions**:
1. Verify IAM roles: `AWSCloudFormationStackSetExecutionRole` and `AWSCloudFormationStackSetAdministrationRole`
2. Check SCP restrictions
3. Review CloudFormation logs in member accounts

### Config Aggregator Not Showing Data

**Issue**: Aggregator shows no results

**Solutions**:
1. Wait 15 minutes for initial aggregation
2. Verify Config is enabled in member accounts
3. Check aggregator role permissions

### SCP Blocking Legitimate Operations

**Issue**: Developers can't create secrets even with tags

**Solutions**:
1. Verify tag keys match exactly (case-sensitive)
2. Check for conflicting SCPs higher in the org tree
3. Test in isolated OU first

## References

- [AWS Config Multi-Account Setup](https://docs.aws.amazon.com/config/latest/developerguide/aggregate-data.html)
- [CloudFormation StackSets](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/what-is-cfnstacksets.html)
- [Service Control Policies](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html)
- [Main Documentation](../../docs/multi-account-setup.md)
