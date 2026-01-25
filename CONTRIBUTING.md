# Contributing to AWS Secrets Governance

Thank you for your interest in contributing! This document provides guidelines for contributing to this project.

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Workflow](#development-workflow)
- [Testing Without AWS Account](#testing-without-aws-account)
- [Pull Request Process](#pull-request-process)
- [Coding Standards](#coding-standards)
- [Branch Protection Rules](#branch-protection-rules)

---

## Code of Conduct

- Be respectful and inclusive
- Focus on constructive feedback
- Keep discussions professional and on-topic

---

## Getting Started

### Prerequisites

- Python 3.9+
- Node.js 18+ (for CDK CLI)
- Git
- Text editor or IDE

### Fork and Clone

1. Fork this repository
2. Clone your fork:
   ```bash
   git clone https://github.com/YOUR_USERNAME/aws-secrets-governance.git
   cd aws-secrets-governance
   ```
3. Add upstream remote:
   ```bash
   git remote add upstream https://github.com/nextgentechguru/aws-secrets-governance.git
   ```

### Set Up Development Environment

#### For CDK Development

```bash
cd cdk
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
npm install -g aws-cdk
```

#### For Terraform Development

```bash
# Install Terraform (example for Linux)
wget https://releases.hashicorp.com/terraform/1.7.0/terraform_1.7.0_linux_amd64.zip
unzip terraform_1.7.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/
```

---

## Development Workflow

### 1. Create a Feature Branch

```bash
git checkout -b feature/your-feature-name
# or
git checkout -b fix/bug-description
```

Branch naming conventions:
- `feature/` - New features
- `fix/` - Bug fixes
- `docs/` - Documentation updates
- `refactor/` - Code refactoring

### 2. Make Your Changes

- Keep commits focused and atomic
- Write clear commit messages
- Follow existing code style
- Add comments for complex logic

### 3. Test Locally (See Testing Section)

### 4. Commit Your Changes

```bash
git add .
git commit -m "Brief description of changes"
```

**Good commit message examples:**
- ✅ `Add support for custom SNS topic ARN in governance stack`
- ✅ `Fix IAM policy condition for tag enforcement`
- ✅ `Update architecture docs with EventBridge flow diagram`

**Bad commit message examples:**
- ❌ `Update files`
- ❌ `Fix bug`
- ❌ `WIP`

### 5. Push and Create PR

```bash
git push origin feature/your-feature-name
```

Then open a pull request on GitHub.

---

## Testing Without AWS Account

You can validate your changes without deploying to AWS using these **FREE** options:

### Option 1: CDK Synth (Recommended First Step)

**What it validates:** Template generation, no deployment

```bash
cd cdk
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cdk synth --all
```

**This catches:**
- Syntax errors in Python code
- CDK construct configuration errors
- Template generation issues
- 90% of common mistakes

**Cost:** Free

---

### Option 2: Terraform Validate + Plan

**What it validates:** Syntax and basic logic

```bash
cd terraform
terraform init -backend=false
terraform validate
terraform plan  # Shows what would be created (needs AWS credentials but doesn't deploy)
```

**This catches:**
- HCL syntax errors
- Resource configuration errors
- Variable validation issues
- Missing required parameters

**Cost:** Free (plan doesn't create resources)

---

### Option 3: LocalStack (Full Local Testing)

**What it validates:** Actual deployment to local AWS emulation

```bash
# Install LocalStack
pip install localstack awscli-local

# Start LocalStack
localstack start -d

# Deploy to LocalStack
cd terraform
tflocal init
tflocal apply
```

**This catches:**
- Runtime errors
- Service integration issues
- IAM permission problems
- Full deployment flow

**Cost:** Free (LocalStack Community Edition)

**Note:** Some AWS services (like Config, EventBridge) have limited LocalStack support.

---

### Option 4: AWS Free Tier (Actual Deployment Test)

**What it validates:** Real AWS deployment

```bash
cd cdk
cdk deploy --all
# or
cd terraform/examples/single-account
terraform apply
```

**Cost:** Free within AWS Free Tier limits
- Config rules: $2/rule/month (after free tier)
- S3 storage: ~$0.10/month
- EventBridge: Free (up to 14M events/month)

**Total estimated cost:** $2-5/month if testing for extended periods

---

### Option 5: GitHub Actions (Automated)

Push to your fork and GitHub Actions will automatically run:
- CDK synth
- Terraform validate
- Security scanning
- Code quality checks

**Cost:** Free for public repos

---

## Pull Request Process

### Before Submitting

1. **Update from upstream:**
   ```bash
   git fetch upstream
   git rebase upstream/main
   ```

2. **Run all local tests:**
   ```bash
   # CDK validation
   cd cdk && cdk synth --all

   # Terraform validation
   cd terraform && terraform validate

   # Python syntax check
   python -m compileall cdk/
   ```

3. **Check for secrets:**
   ```bash
   # Ensure no hardcoded credentials
   git diff HEAD | grep -iE '(password|secret|key|token)' || echo "No secrets found"
   ```

### PR Review Checklist

When you create a PR, ensure:

- [ ] **No hardcoded secrets/credentials**
- [ ] **IAM policies follow least privilege**
- [ ] **Code matches existing style**
- [ ] **README updated if needed**
- [ ] **Works with both CDK and Terraform** (if applicable)

### PR Review Workflow

1. **PR arrives** → GitHub notifies maintainers
2. **Review code** → Check for security, quality, alignment
3. **Test locally:**
   ```bash
   git fetch origin pull/ID/head:pr-ID
   git checkout pr-ID
   cd cdk && cdk synth --all
   ```
4. **Request changes or approve**
5. **Merge** → Squash merge recommended for clean history

### Response Times

- Initial review: Within 3-5 business days
- Follow-up: Within 1-2 business days
- Simple fixes (typos, docs): May be merged faster

---

## Coding Standards

### Python (CDK)

- **Style Guide:** PEP 8
- **Line length:** 120 characters max
- **Type hints:** Required for function signatures
- **Docstrings:** Required for classes and complex functions

**Example:**

```python
from typing import Dict, Any
from constructs import Construct

class MyStack(Stack):
    """
    Creates infrastructure for XYZ feature.

    Args:
        scope: CDK scope
        construct_id: Stack identifier
        config: Configuration dictionary
    """

    def __init__(
        self,
        scope: Construct,
        construct_id: str,
        config: Dict[str, Any],
        **kwargs
    ) -> None:
        super().__init__(scope, construct_id, **kwargs)

        # Implementation
```

**Linting:**

```bash
cd cdk
black .  # Auto-format
flake8 . --max-line-length=120
pylint stacks/
```

---

### Terraform (HCL)

- **Style Guide:** HashiCorp Configuration Language style guide
- **Formatting:** Use `terraform fmt`
- **Variables:** Always include description
- **Outputs:** Always include description

**Example:**

```hcl
variable "unused_threshold_days" {
  description = "Number of days a secret can be unused before flagged for deletion"
  type        = number
  default     = 90

  validation {
    condition     = var.unused_threshold_days > 0 && var.unused_threshold_days <= 365
    error_message = "Threshold must be between 1 and 365 days."
  }
}
```

**Linting:**

```bash
cd terraform
terraform fmt -check -recursive
terraform validate
tflint  # Optional: install tflint for advanced checks
```

---

### Documentation (Markdown)

- **Line length:** 120 characters (soft limit)
- **Headers:** Use ATX-style (`#`)
- **Code blocks:** Always specify language
- **Links:** Use reference-style for readability

**Example:**

```markdown
## Architecture

The solution uses [AWS Config][config-docs] for detection.

[config-docs]: https://docs.aws.amazon.com/config/
```

---

## Branch Protection Rules

The `main` branch has these protections enabled:

### Required Checks

- ✅ CDK synth must pass
- ✅ Terraform validate must pass
- ✅ No hardcoded secrets detected
- ✅ At least 1 approval required

### Merge Requirements

- ✅ Pull request review required
- ✅ Stale approvals dismissed on new commits
- ✅ Require signed commits (optional but recommended)

### Merge Method

- **Recommended:** Squash and merge (keeps history clean)
- **Allowed:** Merge commit (for feature branches with meaningful history)
- **Not allowed:** Rebase and merge (can cause confusion in collaborative repos)

---

## Common Contribution Scenarios

### Scenario 1: Fix a Typo in Documentation

```bash
git checkout -b docs/fix-readme-typo
# Edit README.md
git commit -m "Fix typo in Quick Start section"
git push origin docs/fix-readme-typo
# Open PR
```

**Estimated time:** 5 minutes
**Testing needed:** None (docs-only)

---

### Scenario 2: Add a New Feature (e.g., Slack Notifications)

```bash
git checkout -b feature/add-slack-notifications
# Create new files or modify existing
cd cdk && cdk synth --all  # Test CDK
cd ../terraform && terraform validate  # Test Terraform
git commit -m "Add Slack notification support to governance stack"
git push origin feature/add-slack-notifications
# Open PR with detailed description
```

**Estimated time:** 1-3 hours
**Testing needed:** CDK synth + Terraform validate (minimum)

---

### Scenario 3: Report a Bug

1. Check if issue already exists
2. Open a new issue with:
   - Clear title
   - Steps to reproduce
   - Expected vs actual behavior
   - Environment details (AWS region, CDK/Terraform version)
   - Relevant logs or error messages

**Use the bug report template** (if available)

---

## Need Help?

- **Questions:** Open a GitHub Discussion
- **Bugs:** Open a GitHub Issue
- **Security vulnerabilities:** Email security contact (see SECURITY.md)
- **General chat:** Discussions tab

---

## License

By contributing, you agree that your contributions will be licensed under the MIT License.

---

## Recognition

Contributors will be recognized in:
- GitHub Contributors page
- Release notes (for significant contributions)
- README.md (for major features)

Thank you for making this project better! 🙌
