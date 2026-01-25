## Description

<!-- Provide a brief description of the changes in this PR -->

## Type of Change

- [ ] Bug fix (non-breaking change which fixes an issue)
- [ ] New feature (non-breaking change which adds functionality)
- [ ] Breaking change (fix or feature that would cause existing functionality to not work as expected)
- [ ] Documentation update
- [ ] Infrastructure/configuration change

## Related Issue

<!-- Link to the issue this PR addresses (if applicable) -->
Closes #

## PR Review Checklist

### Security

- [ ] No hardcoded secrets/credentials in code
- [ ] IAM policies follow least privilege principle
- [ ] Code matches existing security standards
- [ ] No accidentally committed sensitive files (.env, credentials.json, etc.)

### Code Quality

- [ ] README updated if needed
- [ ] Code follows existing style guide
- [ ] Comments added for complex logic
- [ ] Works with both CDK and Terraform (if applicable)

### Testing

- [ ] CDK synth passes (`cd cdk && cdk synth`)
- [ ] Terraform validate passes (`cd terraform && terraform validate`)
- [ ] Python files compile without errors
- [ ] Tested locally (see testing instructions below)

### Documentation

- [ ] Architecture docs updated (if architecture changed)
- [ ] Tagging strategy docs updated (if tags changed)
- [ ] Examples updated (if deployment changed)
- [ ] Comments explain "why", not just "what"

## How to Test This PR Locally

```bash
# For reviewers: test this PR locally without AWS account
git fetch origin pull/ID/head:pr-ID
git checkout pr-ID

# Option 1: CDK Synth (validates template generation)
cd cdk
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cdk synth --all

# Option 2: Terraform Validate (validates syntax)
cd terraform
terraform init -backend=false
terraform validate
terraform plan  # Shows what would be created

# Option 3: Python syntax check
cd cdk
python -m compileall .
```

## Changes Made

<!-- List the specific changes in this PR -->

-
-
-

## Screenshots/Logs (if applicable)

<!-- Add screenshots or logs demonstrating the changes -->

## Deployment Impact

- [ ] No impact - documentation/comments only
- [ ] Low impact - new optional features
- [ ] Medium impact - changes to existing resources
- [ ] High impact - breaking changes requiring migration

## Rollback Plan

<!-- How can this change be reverted if issues arise? -->

## Additional Notes

<!-- Any additional context, concerns, or discussion points -->

---

**For Maintainers:**

- [ ] Code reviewed for security issues
- [ ] Architecture aligns with existing patterns
- [ ] No unnecessary complexity added
- [ ] Deployment tested (or marked as docs-only)
- [ ] Squash merge recommended for clean history
