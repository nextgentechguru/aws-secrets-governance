# Tagging Strategy

Comprehensive guide to the tagging standards for AWS Secrets Manager governance.

## Table of Contents

- [Tag Categories](#tag-categories)
- [Required Tags](#required-tags)
- [Governance Tags](#governance-tags)
- [Enforcement Mechanisms](#enforcement-mechanisms)
- [Migration Strategy](#migration-strategy)
- [Tag Value Standards](#tag-value-standards)
- [Multi-Account Considerations](#multi-account-considerations)

---

## Tag Categories

### 1. Required Tags (Enforced at Creation)

These tags **must** be present when creating any secret. Attempts to create secrets without these tags will be denied.

### 2. Governance Tags (Optional)

These tags modify cleanup behavior but are not required for secret creation.

### 3. Operational Tags (Recommended)

Additional tags for operational excellence, not enforced by this solution.

---

## Required Tags

### owner-team

**Purpose**: Establishes ownership and accountability for the secret.

**Format**: Lowercase, hyphen-separated team name

**Valid Examples**:
- `backend-team`
- `data-platform`
- `mobile-engineering`
- `platform-ops`

**Invalid Examples**:
- `Backend Team` (spaces not allowed)
- `backend_team` (underscores not standard)
- `John.Doe@company.com` (individual names, not teams)

**Why This Tag**:
- Enables quick identification of secret owners
- Supports lifecycle notifications to the right team
- Facilitates cost attribution
- Required for cleanup approval workflows

**How to Find the Right Value**:
```bash
# List your organization's teams
aws organizations list-organizational-units-for-parent \
  --parent-id r-xxxx
```

---

### environment

**Purpose**: Determines cleanup policy and recovery window behavior.

**Format**: Lowercase, predefined values only

**Valid Values**:
- `prod` - Production secrets (30-day recovery window)
- `non-prod` - Staging, QA, development (no recovery window)
- `sandbox` - Ephemeral environments (immediate deletion)

**Invalid Examples**:
- `production` (use `prod`)
- `dev` (use `non-prod` or `sandbox`)
- `test` (use `non-prod`)

**Why This Tag**:
- Determines deletion safety level
- Controls recovery window duration
- Enables environment-specific policies
- Required for compliance reporting

**Decision Tree**:
```
Is this secret used in customer-facing production? → YES → `prod`
                                                    → NO  ↓
Is this environment persistent (>30 days)? → YES → `non-prod`
                                           → NO  → `sandbox`
```

---

### cost-center

**Purpose**: Enables financial tracking and chargeback reporting.

**Format**: Alphanumeric, typically `CC-` prefix + number or department code

**Valid Examples**:
- `CC-1234`
- `engineering`
- `marketing`
- `product-team-5`

**Invalid Examples**:
- (empty value)
- `unknown`

**Why This Tag**:
- Supports FinOps initiatives
- Enables cost allocation reports
- Tracks cleanup savings by department
- Required for budget accountability

**How to Find the Right Value**:
```bash
# Query your organization's cost centers
aws ce get-cost-and-usage \
  --time-period Start=2026-01-01,End=2026-01-31 \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --group-by Type=TAG,Key=cost-center
```

---

## Governance Tags

### cleanup-approved

**Purpose**: Pre-authorizes automatic deletion of production secrets.

**Format**: Boolean string

**Valid Values**:
- `true` - Enables auto-deletion for this prod secret
- `false` or (not set) - Requires manual approval

**When to Use**:
- Secrets with no business impact if deleted
- Secrets easily recreated from other sources
- Non-customer-facing prod infrastructure

**When NOT to Use**:
- Customer encryption keys
- Payment gateway credentials
- Primary database passwords

**Example**:
```bash
# Tag a prod secret as approved for cleanup
aws secretsmanager tag-resource \
  --secret-id prod/feature-flag-api-key \
  --tags '[
    {"Key":"cleanup-approved","Value":"true"}
  ]'
```

**Impact**:
```
WITHOUT tag:
  Unused prod secret → EventBridge → SNS notification → Manual review

WITH cleanup-approved=true:
  Unused prod secret → EventBridge → SSM Auto-delete (30-day recovery)
```

---

### cleanup-exempt-until

**Purpose**: Temporarily exempt a secret from cleanup automation.

**Format**: ISO 8601 date (`YYYY-MM-DD`)

**Valid Examples**:
- `2026-12-31`
- `2027-03-15`

**Invalid Examples**:
- `12/31/2026` (wrong format)
- `31-12-2026` (wrong format)
- `indefinite` (must be a date)

**When to Use**:
- Planned migrations (secret will be replaced soon)
- Seasonal secrets (used annually but unused most of the year)
- Deprecated APIs with extended sunset periods

**Example Scenario**:

```bash
# Legacy API key used once per year during annual reporting
aws secretsmanager tag-resource \
  --secret-id prod/annual-report-api \
  --tags '[
    {"Key":"cleanup-exempt-until","Value":"2027-12-31"},
    {"Key":"exemption-reason","Value":"Used for annual financial reporting"}
  ]'
```

**Automatic Expiry**:

When the date passes, the secret becomes subject to normal cleanup rules. To implement:

1. **Option A**: Extend EventBridge rule to check tag value
2. **Option B**: Lambda function filters out secrets with valid exemption dates
3. **Option C**: Manual quarterly review of exemptions

---

## Enforcement Mechanisms

### 1. IAM Policy Enforcement (Preventive)

**Scope**: Applied to developer/service roles

**Effect**: Denies API calls when tags are missing

**Policy**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyCreateSecretWithoutRequiredTags",
      "Effect": "Deny",
      "Action": "secretsmanager:CreateSecret",
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/owner-team": "true",
          "aws:RequestTag/environment": "true",
          "aws:RequestTag/cost-center": "true"
        }
      }
    }
  ]
}
```

**Attach to Roles**:
```bash
aws iam attach-role-policy \
  --role-name DeveloperRole \
  --policy-arn arn:aws:iam::123456789012:policy/SecretsManagerTaggingEnforcement
```

---

### 2. Service Control Policy (Multi-Account)

**Scope**: Applied org-wide or to specific OUs

**Effect**: Enforces tagging even for admin roles

**When to Use**: AWS Organizations with multiple accounts

**Example SCP**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyUntaggedSecretsCreation",
      "Effect": "Deny",
      "Action": "secretsmanager:CreateSecret",
      "Resource": "*",
      "Condition": {
        "Null": {
          "aws:RequestTag/owner-team": "true"
        }
      }
    }
  ]
}
```

**Apply to Organization**:
```bash
aws organizations attach-policy \
  --policy-id p-xxxxxxxx \
  --target-id r-xxxx
```

---

### 3. AWS Config Rules (Detective)

**Scope**: Detects existing untagged secrets

**Effect**: Marks secrets as non-compliant for remediation

**Config Rule** (for detection only, separate from unused detection):
```bash
aws configservice put-config-rule \
  --config-rule '{
    "ConfigRuleName": "secretsmanager-required-tags",
    "Source": {
      "Owner": "AWS",
      "SourceIdentifier": "REQUIRED_TAGS"
    },
    "InputParameters": "{\"tag1Key\":\"owner-team\",\"tag2Key\":\"environment\",\"tag3Key\":\"cost-center\"}",
    "Scope": {
      "ComplianceResourceTypes": ["AWS::SecretsManager::Secret"]
    }
  }'
```

---

## Migration Strategy

### For Existing Secrets (Untagged)

**Goal**: Tag all existing secrets without disruption.

#### Phase 1: Discovery (Week 1)

```bash
# List all untagged secrets
aws secretsmanager list-secrets \
  --query 'SecretList[?!Tags || !contains(Tags[*].Key, `owner-team`)].[Name, ARN]' \
  --output table

# Export to CSV for team review
aws secretsmanager list-secrets \
  --query 'SecretList[*].[Name,ARN,Tags]' \
  --output json > secrets-inventory.json
```

#### Phase 2: Mapping (Week 2)

Create a mapping file (`secrets-tagging-plan.csv`):

```csv
SecretName,OwnerTeam,Environment,CostCenter
prod/database-password,backend-team,prod,engineering
dev/api-key,frontend-team,non-prod,engineering
sandbox/test-credentials,qa-team,sandbox,qa
```

#### Phase 3: Bulk Tagging (Week 3)

```bash
# Script to apply tags from CSV
while IFS=, read -r secret_name owner_team environment cost_center; do
  aws secretsmanager tag-resource \
    --secret-id "$secret_name" \
    --tags \
      Key=owner-team,Value="$owner_team" \
      Key=environment,Value="$environment" \
      Key=cost-center,Value="$cost_center"
done < secrets-tagging-plan.csv
```

#### Phase 4: Enforcement (Week 4)

```bash
# Deploy tagging enforcement policy
cd cdk && cdk deploy SecretsTaggingEnforcement

# OR
cd terraform && terraform apply -target=module.tagging
```

#### Phase 5: Validation (Week 5)

```bash
# Verify all secrets are tagged
aws configservice start-config-rules-evaluation \
  --config-rule-names secretsmanager-required-tags

# Check compliance
aws configservice describe-compliance-by-config-rule \
  --config-rule-names secretsmanager-required-tags
```

---

## Tag Value Standards

### Naming Conventions

**Consistency is Critical**: Tag values are case-sensitive and must match exactly.

| Standard | Example | Why |
|----------|---------|-----|
| Lowercase | `backend-team` | Prevents `Backend-Team` vs `backend-team` issues |
| Hyphens, not underscores | `data-platform` | AWS convention for tag keys |
| No spaces | `mobile-eng` not `mobile eng` | API compatibility |
| Alphanumeric + hyphens only | `team-5` | Avoids special character issues |

### Creating a Tag Value Registry

Maintain a source of truth for valid tag values:

**Option 1: DynamoDB Table**

```bash
aws dynamodb create-table \
  --table-name TagRegistry \
  --attribute-definitions \
    AttributeName=TagKey,AttributeType=S \
    AttributeName=TagValue,AttributeType=S \
  --key-schema \
    AttributeName=TagKey,KeyType=HASH \
    AttributeName=TagValue,KeyType=RANGE
```

**Option 2: S3 + Lambda Validator**

Store approved values in S3, validate via Lambda on CreateSecret API call.

**Option 3: AWS Organizations Tag Policies**

```json
{
  "tags": {
    "environment": {
      "tag_key": {
        "@@assign": "environment"
      },
      "tag_value": {
        "@@assign": ["prod", "non-prod", "sandbox"]
      }
    }
  }
}
```

---

## Multi-Account Considerations

### Consistent Tagging Across Accounts

**Challenge**: Each account may have different team structures.

**Solution**: Use AWS Organizations tag policies to enforce org-wide standards.

### Cost Center Mapping

Map AWS accounts to cost centers:

```json
{
  "accounts": {
    "123456789012": "engineering",
    "210987654321": "marketing",
    "555555555555": "operations"
  }
}
```

Automatically apply account-level cost center to all secrets in that account.

### Tag Synchronization

For multi-region secrets, ensure tags are synced:

```python
# Pseudocode for tag synchronization Lambda
def sync_tags(event):
    primary_region = "us-east-1"
    replica_region = "us-west-2"

    secret_name = event['detail']['requestParameters']['name']

    # Get tags from primary
    tags = sm_client.describe_secret(SecretId=secret_name)['Tags']

    # Apply to replica
    sm_client_replica = boto3.client('secretsmanager', region_name=replica_region)
    sm_client_replica.tag_resource(SecretId=secret_name, Tags=tags)
```

---

## Troubleshooting

### Error: "AccessDenied" When Creating Secret

**Cause**: Missing required tags in CreateSecret call.

**Solution**:
```bash
# ❌ WRONG (missing tags)
aws secretsmanager create-secret --name test/secret --secret-string "value"

# ✅ CORRECT (with required tags)
aws secretsmanager create-secret \
  --name test/secret \
  --secret-string "value" \
  --tags '[
    {"Key":"owner-team","Value":"backend-team"},
    {"Key":"environment","Value":"dev"},
    {"Key":"cost-center","Value":"engineering"}
  ]'
```

### Existing Secret Needs Tags

```bash
# Add tags to existing secret
aws secretsmanager tag-resource \
  --secret-id existing-secret \
  --tags \
    Key=owner-team,Value=platform-team \
    Key=environment,Value=prod \
    Key=cost-center,Value=CC-1234
```

### Verify Tags Are Applied

```bash
# Describe secret to see tags
aws secretsmanager describe-secret --secret-id my-secret \
  --query 'Tags' --output table
```

---

## References

- [AWS Tagging Best Practices](https://docs.aws.amazon.com/whitepapers/latest/tagging-best-practices/tagging-best-practices.html)
- [AWS Organizations Tag Policies](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_tag-policies.html)
- [Secrets Manager Tagging](https://docs.aws.amazon.com/secretsmanager/latest/userguide/managing-secrets_tagging.html)
