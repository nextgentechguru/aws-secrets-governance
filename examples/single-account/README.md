# Single Account Deployment

This example deploys the complete secrets governance solution to a single AWS account.

## Prerequisites

1. **AWS CLI configured** with credentials for your target account
2. **Terraform 1.0+** installed
3. **AWS Config enabled** in your account (or will be prompted to enable)
4. **IAM permissions** to create:
   - IAM roles and policies
   - Config rules
   - EventBridge rules
   - SNS topics (if using notifications)
   - Secrets Manager secrets (for example)

## Quick Start

```bash
# 1. Copy the example tfvars file
cp terraform.tfvars.example terraform.tfvars

# 2. Edit terraform.tfvars with your settings
# - Set your email for notifications
# - Adjust thresholds if needed
nano terraform.tfvars

# 3. Initialize Terraform
terraform init

# 4. Review the plan
terraform plan

# 5. Deploy
terraform apply

# 6. Confirm SNS subscription email (if notifications enabled)
# Check your email and click the confirmation link
```

## What Gets Deployed

- **Tagging Enforcement**: IAM policy denying untagged secret creation
- **Detection**: AWS Config rule flagging secrets unused >90 days
- **Governance**: EventBridge rule routing compliance events
- **Remediation**: SSM Automation role for safe secret deletion
- **Notifications** (optional): SNS topic for compliance alerts

## Post-Deployment Steps

### 1. Attach Tagging Policy to Roles

The tagging enforcement policy must be attached to developer/service roles:

```bash
# Get the policy ARN from Terraform output
POLICY_ARN=$(terraform output -raw tagging_policy_arn)

# Attach to a role
aws iam attach-role-policy \
  --role-name DeveloperRole \
  --policy-arn $POLICY_ARN
```

### 2. Enable AWS Config (if not already enabled)

```bash
# Check if Config is enabled
aws configservice describe-configuration-recorders

# If empty, enable Config:
# Go to AWS Console > Config > Get Started
# Or use AWS CLI to create recorder and delivery channel
```

### 3. Test the Workflow

Create a test secret with proper tags:

```bash
aws secretsmanager create-secret \
  --name test/governance-demo \
  --secret-string '{"key":"value"}' \
  --tags '[
    {"Key":"owner-team","Value":"platform"},
    {"Key":"environment","Value":"dev"},
    {"Key":"cost-center","Value":"engineering"}
  ]'
```

## Monitoring

### View Config Compliance

```bash
# Check Config rule compliance
aws configservice describe-compliance-by-config-rule \
  --config-rule-names secretsmanager-secret-unused
```

### View EventBridge Executions

```bash
# List recent EventBridge rule invocations
aws events list-rule-names-by-target \
  --target-arn $(terraform output -raw automation_role_arn)
```

### Check SSM Automation Executions

```bash
# View recent SSM Automation executions
aws ssm describe-automation-executions \
  --filters Key=DocumentName,Values=AWSConfigRemediation-DeleteSecret \
  --max-results 10
```

## Customization

### Change Detection Threshold

Edit `terraform.tfvars`:

```hcl
unused_threshold_days = 60  # Changed from 90 to 60 days
```

Then re-apply:

```bash
terraform apply
```

### Add More Required Tags

Edit `../../modules/tagging/main.tf`:

```hcl
locals {
  required_tags = ["owner-team", "environment", "cost-center", "application"]  # Added "application"
}
```

## Cleanup

To remove all resources:

```bash
terraform destroy
```

**Warning**: This will remove the governance infrastructure but will NOT delete existing secrets.

## Cost Estimate

Approximate monthly costs for this deployment:

- AWS Config rules: $2/rule/region/month = **$2**
- EventBridge rules: Free (first 14 million invocations/month)
- SNS notifications: $0.50/100,000 emails = **~$0.01**
- Secrets Manager: $0.40/secret/month (for example secret) = **$0.40**

**Total**: ~$2.50/month

The actual cost savings from deleting unused secrets will far exceed this operational cost.

## Troubleshooting

### Config Rule Not Evaluating

**Issue**: Config rule shows no evaluations

**Solution**:
1. Verify Config recorder is running: `aws configservice describe-configuration-recorder-status`
2. Check if secrets exist in the account
3. Wait 24 hours for initial evaluation

### EventBridge Not Triggering

**Issue**: Non-compliant secrets not being deleted

**Solution**:
1. Check EventBridge rule is enabled: `aws events describe-rule --name secrets-unused-compliance-trigger`
2. Verify IAM role has correct permissions
3. Check CloudWatch Logs for SSM Automation execution errors

### SNS Email Not Received

**Issue**: No notification emails

**Solution**:
1. Check spam folder
2. Verify email subscription is confirmed: `aws sns list-subscriptions`
3. Test with: `aws sns publish --topic-arn <topic-arn> --message "Test"`

## Support

For issues or questions:
- Open an issue on GitHub
- Review the main [README.md](../../README.md)
- Check [docs/architecture.md](../../docs/architecture.md)
