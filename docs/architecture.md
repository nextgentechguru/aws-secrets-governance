# Architecture Deep Dive

This document explains the technical architecture of the AWS Secrets Governance solution, including service selection rationale, data flows, and design decisions.

## Table of Contents

- [System Overview](#system-overview)
- [Component Selection Rationale](#component-selection-rationale)
- [Data Flow](#data-flow)
- [Tag-Based Routing Logic](#tag-based-routing-logic)
- [Recovery Window Strategy](#recovery-window-strategy)
- [Security Considerations](#security-considerations)
- [Scalability & Performance](#scalability--performance)

---

## System Overview

The solution implements a **policy-driven governance workflow** that automatically detects and remediates unused AWS Secrets Manager secrets without manual intervention.

### Core Principles

1. **Continuous Detection**: AWS Config continuously monitors secret access patterns
2. **Event-Driven Remediation**: EventBridge routes compliance events to appropriate automation
3. **Safe Deletion**: SSM Automation implements recoverable deletion with configurable windows
4. **Auditability**: CloudTrail + Config provide complete audit trail without custom logging

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     CONTINUOUS MONITORING                        │
│                                                                  │
│  ┌──────────────┐         ┌──────────────┐                      │
│  │   Secrets    │────────▶│ AWS Config   │                      │
│  │   Manager    │         │              │                      │
│  └──────────────┘         │ Rule:        │                      │
│                           │ Secret       │                      │
│                           │ Unused >90d  │                      │
│                           └──────┬───────┘                      │
│                                  │                               │
│                                  │ Compliance Change Event       │
│                                  ▼                               │
│                           ┌──────────────┐                      │
│                           │  EventBridge │                      │
│                           │              │                      │
│                           │  Filter:     │                      │
│                           │  NON_        │                      │
│                           │  COMPLIANT   │                      │
│                           └──────┬───────┘                      │
│                                  │                               │
│                    ┌─────────────┴─────────────┐                │
│                    │                           │                │
│                    ▼                           ▼                │
│            ┌──────────────┐           ┌──────────────┐          │
│            │     SSM      │           │     SNS      │          │
│            │  Automation  │           │ Notification │          │
│            │              │           │              │          │
│            │  Delete      │           │  Alert team  │          │
│            │  Secret      │           │              │          │
│            └──────────────┘           └──────────────┘          │
│                    │                                            │
│                    ▼                                            │
│            ┌──────────────┐                                     │
│            │   Secret     │                                     │
│            │   Deleted    │                                     │
│            │              │                                     │
│            │   Recovery   │                                     │
│            │   Window:    │                                     │
│            │   30 days    │                                     │
│            └──────────────┘                                     │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Component Selection Rationale

### Why AWS Config?

**Alternative Considered**: Lambda + EventBridge scheduled rule

**Reasons for Config**:

1. **Built-in Compliance Tracking**: Native compliance status without custom state management
2. **Historical Data**: Automatic tracking of compliance changes over time
3. **Multi-Account Support**: Config Aggregator provides org-wide visibility
4. **Managed Rule Available**: `SECRETSMANAGER_SECRET_UNUSED` is AWS-maintained
5. **No Code Maintenance**: No Lambda function to maintain, patch, or monitor

**Trade-off**: $2/rule/month cost vs. Lambda's $0 (first 1M requests free)

**Decision**: Config's operational simplicity and native compliance tracking justify the cost.

### Why EventBridge?

**Alternative Considered**: Config Remediation Actions (direct SSM trigger)

**Reasons for EventBridge**:

1. **Flexibility**: Can add multiple targets (SNS, Lambda, Step Functions)
2. **Filtering**: Filter by tags before triggering remediation
3. **Cross-Account Routing**: Can route to centralized security account
4. **Observability**: CloudWatch Logs integration for debugging
5. **No Hard Coupling**: Decouples detection from remediation

**Trade-off**: Additional hop in the workflow vs. simpler Config-direct remediation

**Decision**: EventBridge's flexibility enables future enhancements (e.g., approval workflows).

### Why Systems Manager Automation?

**Alternative Considered**: Lambda function calling DeleteSecret API

**Reasons for SSM Automation**:

1. **AWS-Managed Document**: `AWSConfigRemediation-DeleteSecret` is maintained by AWS
2. **Built-in Retry Logic**: Automatic retries on transient failures
3. **Execution History**: Native tracking of automation runs
4. **Parameter Validation**: Built-in validation of SecretId and recovery window
5. **No Code Deployment**: No function packaging or deployment pipeline

**Trade-off**: Less control over deletion logic vs. custom Lambda

**Decision**: Use AWS-managed automation unless custom logic is needed (e.g., approval workflows).

### Why IAM Policy Enforcement (vs. Lambda Validator)?

**Alternative Considered**: Lambda function validating tags on secret creation

**Reasons for IAM Policy**:

1. **Enforcement Point Proximity**: Denies at API call, not after creation
2. **No Runtime**: Works without Lambda cold starts or execution costs
3. **No Bypass**: Cannot be circumvented by disabling a Lambda function
4. **Audit Trail**: CloudTrail shows denied API calls clearly
5. **Lower Latency**: No additional hop through Lambda

**Trade-off**: Less flexible than custom validation logic

**Decision**: IAM policies provide stronger enforcement with lower operational overhead.

---

## Data Flow

### 1. Secret Creation Flow (with Tagging Enforcement)

```
Developer creates secret
        │
        ▼
IAM evaluates CreateSecret request
        │
        ├─── Has required tags? ───── YES ────▶ Secret created
        │                                       Tags: owner-team, environment, cost-center
        │
        └─── NO ─────▶ AccessDenied error
                       (Secret not created)
```

### 2. Detection Flow

```
Every 24 hours (or on resource change)
        │
        ▼
Config evaluates rule: SECRETSMANAGER_SECRET_UNUSED
        │
        ├─── Secret accessed in last 90 days? ── YES ──▶ COMPLIANT
        │
        └─── NO ─────▶ NON_COMPLIANT
                       │
                       ▼
                   Config publishes compliance change event
                       │
                       ▼
                   EventBridge receives event
```

### 3. Remediation Flow

```
EventBridge receives NON_COMPLIANT event
        │
        ▼
Filter: configRuleName == "secretsmanager-secret-unused"
        │
        ▼
Trigger SSM Automation: AWSConfigRemediation-DeleteSecret
        │
        ▼
SSM assumes automation role
        │
        ▼
Call DeleteSecret API
   Parameters:
   - SecretId: <from event>
   - RecoveryWindowInDays: 30 (for prod)
   - ForceDeleteWithoutRecovery: false
        │
        ▼
Secret marked for deletion
(Can be restored within 30 days)
        │
        ▼
After 30 days: Secret permanently deleted
```

---

## Tag-Based Routing Logic

### Required Tags (Enforced at Creation)

| Tag | Purpose | Values | Enforced By |
|-----|---------|--------|-------------|
| `owner-team` | Accountability | `backend-team`, `data-team` | IAM Policy |
| `environment` | Policy routing | `prod`, `non-prod`, `sandbox` | IAM Policy |
| `cost-center` | FinOps tracking | `CC-1234` | IAM Policy |

### Governance Tags (Optional, Control Behavior)

| Tag | Purpose | Values | Behavior |
|-----|---------|--------|----------|
| `cleanup-approved` | Pre-authorize deletion | `true`, `false` | If `true`, prod secrets auto-delete |
| `cleanup-exempt-until` | Temporary exemption | `2026-12-31` | Exempt until date |

### Policy Matrix

| Environment Tag | cleanup-approved | cleanup-exempt-until | Action |
|-----------------|------------------|----------------------|--------|
| `sandbox` | any | any | Auto-delete, no recovery window |
| `non-prod` | any | any | Auto-delete, no recovery window |
| `prod` | `true` | not set | Delete with 30-day recovery |
| `prod` | not set | valid future date | Skip until date passes |
| `prod` | not set | not set | SNS notify, manual approval |

### Implementation Note

The current implementation **does not** differentiate by environment tag in the EventBridge rule. To implement environment-specific logic:

**Option 1: EventBridge Content Filtering**

Add content-based filtering to the EventBridge rule:

```json
{
  "detail": {
    "resourceInfo": {
      "tags": {
        "environment": ["sandbox", "non-prod"]
      }
    }
  }
}
```

**Option 2: Custom SSM Document**

Create a custom SSM Automation document that:
1. Describes the secret
2. Reads `environment` tag
3. Sets `RecoveryWindowInDays` based on environment

---

## Recovery Window Strategy

### Why 30 Days for Production?

1. **Incident Response Time**: Allows for weekend + holiday discovery
2. **Secrets Manager Limit**: Maximum recovery window is 30 days
3. **Compliance Balance**: Long enough for recovery, short enough to reduce cost
4. **Industry Standard**: Most organizations use 30-day backup retention

### Why No Recovery for Non-Prod?

1. **Cost Optimization**: Non-prod secrets are cheaper to recreate
2. **Faster Cleanup**: Immediate deletion reduces monthly secret count
3. **Lower Risk**: Non-prod secrets have less business impact
4. **Encourage Hygiene**: Forces teams to maintain proper secret lifecycle

### Customization

To change recovery windows, modify:

**CDK**: `cdk/cdk.json`
```json
{
  "context": {
    "prod_recovery_window_days": 14
  }
}
```

**Terraform**: `terraform/terraform.tfvars`
```hcl
prod_recovery_window_days = 14
```

---

## Security Considerations

### Least Privilege IAM

Each component uses minimum required permissions:

**SSM Automation Role**:
- `secretsmanager:DescribeSecret` - Read metadata
- `secretsmanager:DeleteSecret` - Delete only
- **NOT** granted: `GetSecretValue`, `PutSecretValue`, `UpdateSecret`

**EventBridge Role**:
- `ssm:StartAutomationExecution` - Limited to specific document
- `iam:PassRole` - Only for SSM service principal
- **NOT** granted: `ssm:*`, `iam:PassRole` (broad)

### Audit Trail

**CloudTrail captures**:
- Secret creation with tags (`CreateSecret`)
- Policy denials (`AccessDenied` errors)
- Config compliance changes (`PutEvaluations`)
- EventBridge invocations (`Invoke`)
- SSM executions (`StartAutomationExecution`)
- Secret deletions (`DeleteSecret`)

**Config Timeline shows**:
- When secret became non-compliant
- Historical compliance state
- Tag changes

### Preventing Circumvention

**Attack Vector**: Developer removes required tags after creation

**Mitigation**: Tagging policy denies `UntagResource` for required tags:

```json
{
  "Effect": "Deny",
  "Action": "secretsmanager:UntagResource",
  "Condition": {
    "ForAnyValue:StringEquals": {
      "aws:TagKeys": ["owner-team", "environment", "cost-center"]
    }
  }
}
```

---

## Scalability & Performance

### Config Evaluation Frequency

- **Default**: 24-hour periodic evaluation
- **On Change**: Immediate when resource config changes
- **Limitation**: Up to 100K resources per rule (AWS limit)

**For >100K secrets**: Split into multiple rules by tag or name pattern.

### EventBridge Throughput

- **Soft Limit**: 10,000 events/sec per account
- **Hard Limit**: Can request increase to 100,000/sec
- **Our Usage**: 1 event per secret becoming non-compliant

**Estimate**: Even at 10,000 secrets flagged simultaneously, well within limits.

### SSM Automation Concurrency

- **Default Concurrency**: 5 simultaneous executions per account
- **Max Concurrency**: 100 (can be increased)

**For large cleanups**: Request concurrency increase or batch deletions.

### Cost at Scale

| Secrets Count | Monthly Cost (Before Cleanup) | Config Cost | Net Savings |
|---------------|-------------------------------|-------------|-------------|
| 100 | $40 | $2 | $38/month |
| 1,000 | $400 | $2 | $398/month |
| 10,000 | $4,000 | $2 | $3,998/month |

**Assumption**: 50% of secrets unused and deleted.

---

## Future Enhancements

### Approval Workflow

Add Step Functions workflow for production secrets:

```
Config Event → EventBridge → Step Functions
  → SNS Notification
  → Wait for approval token
  → If approved → SSM Automation
  → If denied → Mark exempt
```

### Rotation Tracking

Extend detection to flag:
- Secrets not rotated in 90 days
- Secrets with rotation disabled

### Cost Attribution

Use `cost-center` tag to:
- Generate chargebacks by team
- Track cleanup savings per department

### Multi-Region Deployment

Deploy via StackSets to all enabled regions automatically.

---

## References

- [AWS Config Rules](https://docs.aws.amazon.com/config/latest/developerguide/evaluate-config.html)
- [EventBridge Event Patterns](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-event-patterns.html)
- [SSM Automation Documents](https://docs.aws.amazon.com/systems-manager/latest/userguide/automation-documents.html)
- [Secrets Manager Pricing](https://aws.amazon.com/secrets-manager/pricing/)
