# Testing Guide

Comprehensive guide for testing AWS Secrets Governance infrastructure **without incurring AWS costs**.

## Table of Contents

- [Testing Philosophy](#testing-philosophy)
- [Testing Options Comparison](#testing-options-comparison)
- [Option 1: CDK Synth](#option-1-cdk-synth-recommended-first-step)
- [Option 2: Terraform Validate + Plan](#option-2-terraform-validate--plan)
- [Option 3: LocalStack](#option-3-localstack-full-local-aws-emulation)
- [Option 4: AWS Free Tier](#option-4-aws-free-tier-actual-deployment)
- [Option 5: GitHub Actions](#option-5-github-actions-automated-ci)
- [Testing Specific Components](#testing-specific-components)
- [Troubleshooting](#troubleshooting)

---

## Testing Philosophy

**Golden Rule:** Validate infrastructure code **before** deploying to AWS.

### Testing Pyramid for IaC

```
        ┌─────────────────┐
        │ Manual Testing  │  ← Costly, slow (AWS Free Tier)
        │  (AWS Account)  │
        └─────────────────┘
              ▲
              │
      ┌───────────────────┐
      │  Integration Test │  ← Medium cost (LocalStack)
      │   (LocalStack)    │
      └───────────────────┘
              ▲
              │
    ┌─────────────────────────┐
    │    Unit/Syntax Tests    │  ← Free, fast (Synth/Validate)
    │  (CDK Synth, TF Valid)  │
    └─────────────────────────┘
```

**Start at the bottom, move up only if needed.**

---

## Testing Options Comparison

| Method | What It Validates | Cost | Speed | AWS Account Needed? | Catches % of Issues |
|--------|-------------------|------|-------|---------------------|---------------------|
| **CDK Synth** | Template generation | Free | < 30s | No | 90% |
| **Terraform Validate** | Syntax, basic logic | Free | < 10s | No | 85% |
| **Terraform Plan** | What would be created | Free | < 30s | Yes (creds only) | 95% |
| **LocalStack** | Local AWS emulation | Free* | 1-2 min | No | 70%** |
| **AWS Free Tier** | Actual deployment | ~$2-5/mo | 5-10 min | Yes | 100% |

\* LocalStack Pro ($29/mo) needed for full Config/EventBridge support
** Limited for managed services like Config

---

## Option 1: CDK Synth (Recommended First Step)

### What It Does

- Generates CloudFormation templates from CDK code
- **Does NOT deploy** anything to AWS
- Validates Python syntax, CDK construct logic, and template structure

### Prerequisites

```bash
python --version  # 3.9+
node --version    # 18+
```

### Step-by-Step

```bash
# 1. Navigate to CDK directory
cd cdk

# 2. Create virtual environment
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate

# 3. Install dependencies
pip install -r requirements.txt

# 4. Install CDK CLI (if not already installed)
npm install -g aws-cdk

# 5. Synthesize templates
cdk synth --all
```

### Expected Output

```
Successfully synthesized to /path/to/cdk.out
Supply a stack id (SecretsTaggingEnforcement, SecretsDetection, SecretsRemediation, SecretsGovernance) to display its template.
```

### What Gets Validated

✅ Python syntax errors
✅ CDK construct configuration
✅ CloudFormation template structure
✅ Resource dependencies
✅ IAM policy syntax

❌ Runtime behavior
❌ AWS service quotas
❌ Cross-stack references (partially)

### Inspect Generated Templates

```bash
# View specific stack template
cdk synth SecretsDetection

# Save template to file
cdk synth SecretsGovernance > governance-template.json

# View all templates
ls -lh cdk.out/*.template.json
```

### Common Errors

**Error:** `ModuleNotFoundError: No module named 'aws_cdk'`

**Solution:**
```bash
pip install -r requirements.txt
```

---

**Error:** `jsii.errors.JSIIError: Resolution error`

**Solution:** Conflicting CDK versions. Ensure all `aws-cdk-lib` versions match:
```bash
pip list | grep aws-cdk
pip install --upgrade aws-cdk-lib
```

---

## Option 2: Terraform Validate + Plan

### What It Does

- **Validate:** Checks HCL syntax and resource configurations
- **Plan:** Shows what Terraform would create (requires AWS credentials but **doesn't deploy**)

### Prerequisites

```bash
terraform --version  # 1.0+
```

### Step-by-Step: Validate (No AWS Account)

```bash
# 1. Navigate to Terraform directory
cd terraform

# 2. Initialize (downloads providers, no backend)
terraform init -backend=false

# 3. Validate syntax
terraform validate
```

### Expected Output

```
Success! The configuration is valid.
```

### What Gets Validated

✅ HCL syntax
✅ Resource attribute names
✅ Variable validation rules
✅ Module references

❌ Runtime behavior
❌ AWS quota limits
❌ Cross-resource dependencies

### Step-by-Step: Plan (Requires AWS Credentials)

```bash
# Set AWS credentials (read-only access sufficient)
export AWS_ACCESS_KEY_ID=your_key
export AWS_SECRET_ACCESS_KEY=your_secret
export AWS_REGION=us-east-1

# Run plan (shows what would be created)
terraform plan
```

### Expected Output

```
Plan: 8 to add, 0 to change, 0 to destroy.
```

### Dry-Run vs Actual Deployment

| Command | Deploys? | Needs Credentials? | Cost |
|---------|----------|-------------------|------|
| `terraform validate` | No | No | Free |
| `terraform plan` | No | Yes | Free |
| `terraform apply` | **YES** | Yes | **Costs $$$** |

**Safety Tip:** Always run `plan` before `apply`.

---

## Option 3: LocalStack (Full Local AWS Emulation)

### What It Does

Runs AWS services **locally** on your machine for testing.

### Prerequisites

```bash
docker --version  # 20.10+
pip install localstack awscli-local
```

### Supported Services

| Service | Community (Free) | Pro ($29/mo) |
|---------|------------------|--------------|
| S3 | ✅ | ✅ |
| IAM | ✅ | ✅ |
| Lambda | ✅ | ✅ |
| CloudFormation | ✅ | ✅ |
| EventBridge | ⚠️ Basic | ✅ Full |
| Config | ❌ | ✅ |
| Systems Manager | ⚠️ Partial | ✅ |

**For this project:** Config and EventBridge support is limited in the free tier.

### Step-by-Step

```bash
# 1. Start LocalStack
localstack start -d

# Wait for "Ready" message
localstack status

# 2. Deploy Terraform to LocalStack
cd terraform/examples/single-account
tflocal init
tflocal plan
tflocal apply

# 3. Verify resources
awslocal iam list-policies
awslocal events list-rules

# 4. Clean up
tflocal destroy
localstack stop
```

### Limitations

- Config rules don't evaluate in real-time
- EventBridge triggers may not work fully
- SSM Automation documents limited

**Best for:** Testing IAM policies, basic resource creation.
**Not ideal for:** End-to-end governance workflow testing.

---

## Option 4: AWS Free Tier (Actual Deployment)

### What It Does

Deploys to **real AWS account** for full integration testing.

### Cost Breakdown

| Service | Free Tier | After Free Tier | Est. Monthly Cost |
|---------|-----------|-----------------|-------------------|
| Config Rules | 1st rule free | $2/rule | $2-6 |
| Config Recording | 1,000 items free | $0.003/item | $0-1 |
| EventBridge | 14M events free | Almost never exceeded | $0 |
| S3 (Config snapshots) | 5GB free | $0.023/GB | $0-0.50 |
| **Total** | | | **$2-7/month** |

### Safety Precautions

1. **Use a dedicated test AWS account** (not production)
2. **Set billing alerts:**
   ```bash
   aws budgets create-budget \
     --account-id 123456789012 \
     --budget file://budget.json
   ```
3. **Tag all resources** for easy cleanup:
   ```bash
   # All resources created will have:
   --tags Key=Project,Value=SecretsGovernanceTesting
   ```

### Step-by-Step: CDK Deployment

```bash
# 1. Configure AWS credentials
aws configure

# 2. Bootstrap CDK (one-time setup)
cd cdk
cdk bootstrap

# 3. Deploy
cdk deploy --all

# 4. Verify
aws configservice describe-config-rules
aws events list-rules

# 5. Clean up when done
cdk destroy --all
```

### Step-by-Step: Terraform Deployment

```bash
# 1. Navigate to example
cd terraform/examples/single-account

# 2. Copy and edit variables
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars  # Edit with your values

# 3. Deploy
terraform init
terraform plan
terraform apply

# 4. Verify
terraform show

# 5. Clean up
terraform destroy
```

### Cost Cleanup Checklist

After testing, verify deletion of:

- [ ] Config rules (`aws configservice describe-config-rules`)
- [ ] Config recorder (`aws configservice describe-configuration-recorders`)
- [ ] EventBridge rules (`aws events list-rules`)
- [ ] IAM roles (`aws iam list-roles | grep Secrets`)
- [ ] S3 buckets for Config (`aws s3 ls | grep config`)

---

## Option 5: GitHub Actions (Automated CI)

### What It Does

Automatically runs tests on **every pull request** using GitHub's free runners.

### Prerequisites

- GitHub repository (public or private with Actions enabled)
- `.github/workflows/ci.yml` file (already included in this repo)

### What Gets Tested

1. **CDK Synth** → Validates Python code and template generation
2. **Terraform Validate** → Validates HCL syntax
3. **Security Scan** → Checks for secrets, vulnerabilities
4. **Code Quality** → Linting, formatting

### Viewing Results

1. Go to your PR
2. Click "Checks" tab
3. Expand failed jobs to see errors

### Local Simulation

Test what GitHub Actions will do:

```bash
# Install act (GitHub Actions local runner)
brew install act  # macOS
# or
curl https://raw.githubusercontent.com/nektos/act/master/install.sh | sudo bash

# Run workflows locally
act pull_request
```

---

## Testing Specific Components

### Test Tagging Enforcement

**Goal:** Verify IAM policy denies untagged secret creation.

**Method:** AWS CLI simulation (no actual deployment)

```bash
# Create a test IAM policy document
cat > test-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Deny",
    "Action": "secretsmanager:CreateSecret",
    "Resource": "*",
    "Condition": {
      "Null": {"aws:RequestTag/owner-team": "true"}
    }
  }]
}
EOF

# Simulate policy evaluation
aws iam simulate-principal-policy \
  --policy-source-arn arn:aws:iam::123456789012:user/test \
  --action-names secretsmanager:CreateSecret \
  --resource-arns "arn:aws:secretsmanager:us-east-1:123456789012:secret:test" \
  --context-entries "ContextKeyName=aws:RequestTag/owner-team,ContextKeyValues=,ContextKeyType=stringList"
```

**Expected:** `"EvalDecision": "deny"`

---

### Test Config Rule

**Goal:** Verify Config rule detects unused secrets.

**Method:** Deploy to AWS Free Tier and manually create a secret.

```bash
# Deploy detection stack
cd cdk
cdk deploy SecretsDetection

# Create a test secret (will be unused)
aws secretsmanager create-secret \
  --name test/unused-secret \
  --secret-string "test-value" \
  --tags Key=owner-team,Value=test Key=environment,Value=dev Key=cost-center,Value=test

# Wait 15 minutes for Config to evaluate
sleep 900

# Check compliance
aws configservice describe-compliance-by-config-rule \
  --config-rule-names secretsmanager-secret-unused
```

**Expected:** `"ComplianceType": "NON_COMPLIANT"` (after 90 days of inactivity)

---

### Test EventBridge Rule

**Goal:** Verify EventBridge triggers on Config compliance change.

**Method:** Send test event to EventBridge.

```bash
# Create test event
aws events put-events \
  --entries '[{
    "Source": "aws.config",
    "DetailType": "Config Rules Compliance Change",
    "Detail": "{\"configRuleName\":\"secretsmanager-secret-unused\",\"newEvaluationResult\":{\"complianceType\":\"NON_COMPLIANT\"},\"resourceId\":\"test-secret-arn\"}"
  }]'

# Check CloudWatch Logs for rule execution
aws logs tail /aws/events/secrets-governance --follow
```

---

## Troubleshooting

### CDK Synth Fails with Import Error

**Error:**
```
ImportError: No module named 'aws_cdk'
```

**Solution:**
```bash
cd cdk
source .venv/bin/activate
pip install -r requirements.txt
```

---

### Terraform Validate Fails: "Invalid block definition"

**Error:**
```
Error: Invalid block definition
```

**Solution:** Check for syntax errors (missing braces, quotes). Run:
```bash
terraform fmt -check -recursive
```

---

### LocalStack: Service Not Available

**Error:**
```
Could not connect to the endpoint URL
```

**Solution:**
```bash
# Restart LocalStack
localstack stop
localstack start -d

# Verify status
localstack status
```

---

### AWS Free Tier: Unexpected Charges

**Issue:** Bill higher than expected.

**Solutions:**
1. Delete all test resources: `cdk destroy --all` or `terraform destroy`
2. Check for orphaned resources:
   ```bash
   aws resourcegroupstaggingapi get-resources \
     --tag-filters Key=Project,Values=SecretsGovernanceTesting
   ```
3. Review Cost Explorer for specific charges

---

## Best Practices

1. **Always start with CDK Synth / Terraform Validate** (free, fast)
2. **Use LocalStack for integration testing** (free, but limited)
3. **Reserve AWS Free Tier for final validation** (small cost, full fidelity)
4. **Set billing alerts** before deploying to AWS
5. **Clean up immediately** after testing
6. **Tag all resources** for easy tracking

---

## Quick Reference

| I want to... | Use this method | Command |
|--------------|-----------------|---------|
| Check Python syntax | CDK Synth | `cd cdk && cdk synth` |
| Check Terraform syntax | Terraform Validate | `cd terraform && terraform validate` |
| See what would be created | Terraform Plan | `terraform plan` |
| Test locally without AWS | LocalStack | `localstack start && tflocal apply` |
| Test in real AWS (careful!) | AWS Free Tier | `cdk deploy --all` |
| Automate testing | GitHub Actions | Push to PR |

---

## Summary

**For most contributors:**
1. Run `cdk synth` or `terraform validate`
2. Push to GitHub (Actions will test automatically)
3. Wait for maintainer review

**For advanced testing:**
1. Deploy to AWS Free Tier in a test account
2. Manually trigger Config/EventBridge events
3. Verify full end-to-end flow

**Cost-conscious testing:**
- Free: Synth/Validate (90% coverage)
- $0-2/month: LocalStack + AWS Free Tier (100% coverage)

---

Happy testing! 🧪
