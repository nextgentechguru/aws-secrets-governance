# AWS Secrets Governance

**Policy-driven lifecycle automation for AWS Secrets Manager**

Stop chasing secret owners. Start enforcing policy at scale.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![AWS CDK](https://img.shields.io/badge/AWS%20CDK-Python-orange)](https://aws.amazon.com/cdk/)
[![Terraform](https://img.shields.io/badge/Terraform-1.0+-purple)](https://www.terraform.io/)

---

## The Problem

Unused AWS Secrets Manager secrets are doing two things silently:

1. **Bleeding money** — $0.40/secret/month adds up to $4,800+/year at 1,000 secrets
2. **Expanding attack surface** — Unrotated, unmonitored credentials with no owner

Manual cleanup fails at scale. Quarterly audits, Slack chases, spreadsheet tracking—none of it works when you have 1,000+ secrets across multiple accounts.

**The fix:** Remove humans from per-secret decisions. Let policy govern lifecycle.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                    SECRETS GOVERNANCE FLOW                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐     │
│   │  DETECT  │───▶│  GOVERN  │───▶│ EXECUTE  │───▶│  AUDIT   │     │
│   └──────────┘    └──────────┘    └──────────┘    └──────────┘     │
│        │               │               │               │            │
│   AWS Config      EventBridge     Systems         CloudTrail       │
│   (Continuous     (Policy         Manager         + Config         │
│    Detection)      Routing)       (Safe           History          │
│                                   Deletion)                         │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### How It Works

| Stage | Service | Function |
|-------|---------|----------|
| **Detect** | AWS Config | Continuously flags secrets unused >90 days |
| **Govern** | EventBridge | Routes compliance events by environment tag |
| **Execute** | Systems Manager | Auto-deletes with recovery window for prod |
| **Audit** | CloudTrail + Config | Full evidence trail without custom tooling |

### Policy Matrix

| Environment | Unused >90 Days | Action | Recovery Window |
|-------------|-----------------|--------|-----------------|
| Sandbox | Yes | Auto-delete | None |
| Non-prod | Yes | Auto-delete | None |
| Prod + `cleanup-approved=true` | Yes | Safe delete | 30 days |
| Prod + `cleanup-exempt-until` | Yes | Skip until expiry | N/A |
| Prod + no tag | Yes | Notify + wait | N/A |

---

## Quick Start

### Prerequisites

- AWS CLI configured with appropriate permissions
- Python 3.9+ (for CDK) or Terraform 1.0+
- AWS CDK CLI (`npm install -g aws-cdk`)

### Option 1: AWS CDK (Python)

```bash
# Clone repo
git clone https://github.com/nextgentechguru/aws-secrets-governance.git
cd aws-secrets-governance/cdk

# Install dependencies
python -m venv .venv
source .venv/bin/activate  # On Windows: .venv\Scripts\activate
pip install -r requirements.txt

# Deploy (single account)
cdk deploy --all
```

### Option 2: Terraform

```bash
# Clone repo
git clone https://github.com/nextgentechguru/aws-secrets-governance.git
cd aws-secrets-governance/terraform/examples/single-account

# Initialize and apply
terraform init
terraform plan
terraform apply
```

---

## Repository Structure

```
aws-secrets-governance/
├── README.md
├── LICENSE
├── docs/
│   ├── architecture.md          # Detailed architecture explanation
│   ├── tagging-strategy.md      # Tag standards and enforcement
│   └── multi-account-setup.md   # AWS Organizations rollout guide
├── cdk/
│   ├── app.py                   # CDK app entry point
│   ├── requirements.txt
│   └── stacks/
│       ├── tagging_enforcement.py    # IAM policy for mandatory tags
│       ├── detection.py              # AWS Config rule
│       ├── governance.py             # EventBridge routing
│       └── remediation.py            # SSM automation
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/
│       ├── tagging/             # IAM tagging enforcement
│       ├── detection/           # Config rule
│       ├── governance/          # EventBridge
│       └── remediation/         # SSM targets
├── examples/
│   ├── single-account/          # Quick start deployment
│   └── multi-account/           # AWS Organizations setup
└── diagrams/
    └── architecture.drawio      # Editable architecture diagram
```

---

## Configuration

### Required Tags (Enforced at Secret Creation)

| Tag | Purpose | Example |
|-----|---------|---------|
| `owner-team` | Accountability | `backend-team` |
| `environment` | Policy routing | `prod`, `non-prod`, `sandbox` |
| `cost-center` | FinOps tracking | `CC-5678` |

### Governance Tags (Control Cleanup Behavior)

| Tag | Purpose | Example |
|-----|---------|---------|
| `cleanup-approved` | Pre-authorize prod deletion | `true` |
| `cleanup-exempt-until` | Temporary exemption | `2026-12-31` |

### Variables

#### CDK (`cdk/cdk.json`)

```json
{
  "context": {
    "unused_threshold_days": 90,
    "prod_recovery_window_days": 30,
    "notification_email": "platform-team@company.com"
  }
}
```

#### Terraform (`terraform/terraform.tfvars`)

```hcl
unused_threshold_days    = 90
prod_recovery_window_days = 30
notification_email       = "platform-team@company.com"
```

---

## Deployment Scenarios

### Single Account (Quick Start)

Deploy all components to one AWS account:

```bash
cd cdk && cdk deploy --all
# or
cd terraform/examples/single-account && terraform apply
```

### Multi-Account (AWS Organizations)

1. Deploy Config Aggregator in management account
2. Deploy detection stack to all member accounts via StackSets
3. Centralize EventBridge rules in security/governance account
4. Use SCPs to enforce tagging org-wide

See [docs/multi-account-setup.md](docs/multi-account-setup.md) for detailed walkthrough.

---

## Customization

### Adjust Detection Threshold

Change from 90 days to 60 days:

**CDK:**
```python
# cdk/cdk.json
{
  "context": {
    "unused_threshold_days": 60
  }
}
```

**Terraform:**
```hcl
# terraform/terraform.tfvars
unused_threshold_days = 60
```

### Add Slack Notifications

Extend EventBridge to notify Slack before deletion:

```python
# Add to governance.py
slack_target = targets.LambdaFunction(
    slack_notifier_lambda,
    event=events.RuleTargetInput.from_object({
        "secret_id": events.EventField.from_path("$.detail.resourceId"),
        "environment": events.EventField.from_path("$.detail.resourceInfo.tags.environment")
    })
)
```

---

## Monitoring

### CloudWatch Dashboard

The stack creates visibility into:

- Secrets compliance trend (compliant vs non-compliant)
- Deletions by environment (last 30 days)
- Cost savings estimate

### Athena Queries

Query deletion history:

```sql
SELECT
    eventTime,
    userIdentity.principalId,
    requestParameters.secretId,
    requestParameters.recoveryWindowInDays
FROM cloudtrail_logs
WHERE eventName = 'DeleteSecret'
AND eventTime > date_add('day', -30, current_date)
ORDER BY eventTime DESC
```

---

## Contributing

Contributions welcome! Please open an issue or pull request for:

- Azure Key Vault equivalent
- GCP Secret Manager equivalent
- Additional notification integrations (Teams, PagerDuty)
- Bug fixes and improvements

---

## License

MIT License - see [LICENSE](LICENSE) for details.

---

## Author

**Siddharth Kaul**

Platform Engineering Leader | 20 Years in Cloud Infrastructure, SRE, AI/ML Platforms

- 🔗 [LinkedIn](https://www.linkedin.com/in/siddharth-k-8b41b619/)
- 🌐 [Website](https://siddharthkaul.com)
- 📰 [Substack](https://substack.com/@siddharthkaul)

---

## Star History

If this helped you, consider starring ⭐ the repo—it helps others discover it.