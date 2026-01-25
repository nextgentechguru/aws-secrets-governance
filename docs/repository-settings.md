# GitHub Repository Settings Guide

Complete checklist for securing and configuring the AWS Secrets Governance repository.

## Table of Contents

- [General Settings](#general-settings)
- [Branch Protection Rules](#branch-protection-rules)
- [Code Security Features](#code-security-features)
- [Actions Settings](#actions-settings)
- [Collaborators & Teams](#collaborators--teams)
- [Webhooks & Services](#webhooks--services)

---

## General Settings

### Repository Details

**Settings → General**

| Setting | Recommended Value | Why |
|---------|-------------------|-----|
| **Default Branch** | `main` (protected) | Prevent accidental pushes |
| **Visibility** | Public | Open source sharing |
| **Features - Wikis** | Disabled | Use docs/ folder instead |
| **Features - Projects** | Enabled | Track roadmap |
| **Features - Discussions** | Enabled | Community Q&A |

### Pull Requests

| Setting | Recommended Value | Why |
|---------|-------------------|-----|
| **Allow merge commits** | ✅ Enabled | Preserve feature branch history |
| **Allow squash merging** | ✅ Enabled (Default) | Clean main branch history |
| **Allow rebase merging** | ❌ Disabled | Can cause confusion |
| **Automatically delete head branches** | ✅ Enabled | Keep repo clean |
| **Suggest updating PR branches** | ✅ Enabled | Keep PRs up to date |

### Configure in GitHub UI:

1. Go to **Settings → General**
2. Scroll to **Pull Requests**
3. Check/uncheck boxes as shown above

---

## Branch Protection Rules

### For `main` Branch

**Settings → Branches → Add Rule**

#### Branch name pattern: `main`

| Rule | Enable? | Configuration | Rationale |
|------|---------|---------------|-----------|
| **Require pull request before merging** | ✅ Yes | | Prevent direct pushes |
| ├─ Require approvals | ✅ Yes | **1 approval** | Solo project: 1 is sufficient; Team: 2+ |
| ├─ Dismiss stale approvals | ✅ Yes | | Re-review after changes |
| ├─ Require review from Code Owners | ⚠️ Optional | Create CODEOWNERS file | If you add co-maintainers |
| **Require status checks to pass** | ✅ Yes | | Automated testing |
| ├─ Require branches to be up to date | ✅ Yes | | Prevent merge conflicts |
| ├─ Status checks to require: | | **Select these:** | |
| | | `cdk-validation` | CDK synth must pass |
| | | `terraform-validation` | Terraform validate must pass |
| | | `security-scan` | No secrets/vulnerabilities |
| | | `python-quality` | Code quality checks |
| **Require signed commits** | ⚠️ Optional | | Nice for security credibility |
| **Require linear history** | ❌ No | | Too strict for open source |
| **Include administrators** | ✅ Yes | | Apply rules to yourself too |
| **Allow force pushes** | ❌ No | | Prevent history rewriting |
| **Allow deletions** | ❌ No | | Prevent accidental deletion |

#### How to Configure:

```bash
# Via GitHub CLI (if you have gh installed)
gh api repos/nextgentechguru/aws-secrets-governance/branches/main/protection \
  -X PUT \
  -f required_status_checks[strict]=true \
  -f required_status_checks[contexts][]=cdk-validation \
  -f required_status_checks[contexts][]=terraform-validation \
  -f required_pull_request_reviews[required_approving_review_count]=1 \
  -f required_pull_request_reviews[dismiss_stale_reviews]=true \
  -f enforce_admins=true \
  -f restrictions=null
```

Or manually in GitHub UI:
1. Settings → Branches → Add rule
2. Branch name pattern: `main`
3. Check boxes as shown in table above

---

## Code Security Features

### Enable Dependabot

**Settings → Code security and analysis**

| Feature | Enable? | Configuration | Purpose |
|---------|---------|---------------|---------|
| **Dependency graph** | ✅ Auto-enabled | | Track dependencies |
| **Dependabot alerts** | ✅ Enable | | Get notified of vulnerabilities |
| **Dependabot security updates** | ✅ Enable | | Auto-create PRs to fix vulnerabilities |
| **Dependabot version updates** | ⚠️ Optional | Create `.github/dependabot.yml` | Keep dependencies updated |

#### Create `.github/dependabot.yml`:

```yaml
version: 2
updates:
  # Python dependencies (CDK)
  - package-ecosystem: "pip"
    directory: "/cdk"
    schedule:
      interval: "weekly"
    open-pull-requests-limit: 5

  # GitHub Actions
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
```

### Enable Secret Scanning

| Feature | Enable? | Notes |
|---------|---------|-------|
| **Secret scanning** | ✅ Enable | Detects accidentally committed secrets |
| **Push protection** | ✅ Enable | **Blocks commits with secrets** |

**How to enable:**
1. Settings → Code security and analysis
2. Click **Enable** for "Secret scanning"
3. Click **Enable** for "Push protection"

### Enable Code Scanning (CodeQL)

| Feature | Enable? | Configuration |
|---------|---------|---------------|
| **CodeQL analysis** | ✅ Enable | Use default workflow |

**How to enable:**
1. Settings → Code security and analysis → Code scanning
2. Click **Set up** → **Default**
3. GitHub will auto-create `.github/workflows/codeql.yml`

---

## Actions Settings

### General Actions Permissions

**Settings → Actions → General**

| Setting | Recommended Value | Why |
|---------|-------------------|-----|
| **Actions permissions** | "Allow all actions and reusable workflows" | We use public actions (aquasecurity/trivy, etc.) |
| **Workflow permissions** | "Read and write permissions" | Needed for uploading artifacts |
| **Allow GitHub Actions to create PRs** | ✅ Enable | For Dependabot PRs |

### Secrets and Variables

**Settings → Secrets and variables → Actions**

| Secret/Variable | Type | Required? | Purpose |
|-----------------|------|-----------|---------|
| `INFRACOST_API_KEY` | Secret | ❌ Optional | Cost estimation in PRs |
| `AWS_ACCESS_KEY_ID` | Secret | ❌ Not recommended | Only if testing actual deployment |
| `AWS_SECRET_ACCESS_KEY` | Secret | ❌ Not recommended | Only if testing actual deployment |

**Security Note:** Avoid storing AWS credentials in GitHub Secrets. Use OIDC instead (advanced).

---

## Collaborators & Teams

### Adding Collaborators

**Settings → Collaborators**

| Role | Permissions | Who Should Have It |
|------|-------------|-------------------|
| **Admin** | Full access | Repository owner only |
| **Maintain** | Manage repo without admin | Trusted co-maintainers |
| **Write** | Push to non-protected branches | Regular contributors |
| **Triage** | Manage issues/PRs | Community moderators |
| **Read** | View only | Everyone (public repo) |

**Recommendation:** Start with just yourself as Admin. Add collaborators as needed.

---

## Webhooks & Services

### Optional Integrations

| Service | Purpose | Setup |
|---------|---------|-------|
| **Slack** | Notify channel on PR/issues | Settings → Webhooks → Add webhook |
| **Codecov** | Code coverage tracking | Install Codecov GitHub App |
| **SonarCloud** | Code quality analysis | Install SonarCloud GitHub App |

**Recommendation:** Start simple. Add integrations only if you need them.

---

## Security Checklist Summary

Copy this checklist to verify your settings:

### General

- [ ] Default branch set to `main` and protected
- [ ] Squash merge enabled as default
- [ ] Auto-delete head branches enabled

### Branch Protection (main)

- [ ] Require pull request reviews (1+ approval)
- [ ] Dismiss stale approvals enabled
- [ ] Require status checks enabled:
  - [ ] `cdk-validation`
  - [ ] `terraform-validation`
  - [ ] `security-scan`
- [ ] Require signed commits (optional)
- [ ] Include administrators
- [ ] Disable force pushes
- [ ] Disable branch deletion

### Code Security

- [ ] Dependabot alerts enabled
- [ ] Dependabot security updates enabled
- [ ] Secret scanning enabled
- [ ] Secret scanning push protection enabled
- [ ] CodeQL analysis enabled

### Actions

- [ ] CI workflow (`.github/workflows/ci.yml`) added
- [ ] Workflow permissions set to "Read and write"
- [ ] No AWS credentials stored in secrets (use OIDC or test locally)

---

## Applying These Settings

### Via GitHub CLI

```bash
# Install GitHub CLI
brew install gh  # macOS
# or
sudo apt install gh  # Ubuntu

# Authenticate
gh auth login

# Enable branch protection
gh api repos/nextgentechguru/aws-secrets-governance/branches/main/protection \
  -X PUT \
  -f required_pull_request_reviews[required_approving_review_count]=1 \
  -f required_status_checks[strict]=true \
  -f enforce_admins=true

# Enable Dependabot
gh api repos/nextgentechguru/aws-secrets-governance/automated-security-fixes \
  -X PUT

# Enable secret scanning
gh api repos/nextgentechguru/aws-secrets-governance/vulnerability-alerts \
  -X PUT
```

### Via GitHub UI

1. **Branch Protection:**
   - Settings → Branches → Add rule
   - Configure as shown in [Branch Protection Rules](#branch-protection-rules)

2. **Code Security:**
   - Settings → Code security and analysis
   - Click **Enable** for each feature

3. **Actions:**
   - Settings → Actions → General
   - Configure permissions

---

## Monitoring Compliance

### Check if Settings Are Applied

```bash
# Check branch protection
gh api repos/nextgentechguru/aws-secrets-governance/branches/main/protection | jq

# Check security features
gh api repos/nextgentechguru/aws-secrets-governance | jq '.security_and_analysis'
```

### Expected Output:

```json
{
  "required_status_checks": {
    "strict": true,
    "contexts": ["cdk-validation", "terraform-validation"]
  },
  "required_pull_request_reviews": {
    "required_approving_review_count": 1
  },
  "enforce_admins": {
    "enabled": true
  }
}
```

---

## Common Issues

### Issue: "Status check never completes"

**Cause:** Workflow file has wrong job names.

**Solution:** Check `.github/workflows/ci.yml` job IDs match required checks:
```yaml
jobs:
  cdk-validation:  # Must match required check name
    name: CDK Synth
```

### Issue: "Can't merge even with approvals"

**Cause:** Required status checks not passing.

**Solution:** Click "Details" next to failed check to see logs.

### Issue: "Dependabot PRs failing checks"

**Cause:** Dependency update broke something.

**Solution:** Review Dependabot PR, test locally, then merge or close.

---

## Periodic Review

Review these settings **quarterly**:

- [ ] Are branch protection rules still appropriate?
- [ ] Are all status checks still needed?
- [ ] Are there new security features to enable?
- [ ] Do collaborator permissions need updating?

---

## References

- [GitHub Branch Protection Docs](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/defining-the-mergeability-of-pull-requests/about-protected-branches)
- [GitHub Security Best Practices](https://docs.github.com/en/code-security/getting-started/securing-your-repository)
- [Dependabot Configuration](https://docs.github.com/en/code-security/dependabot/dependabot-version-updates/configuration-options-for-the-dependabot.yml-file)

---

**These settings balance security and usability for an open-source infrastructure project.** Adjust based on your team size and contribution volume.
