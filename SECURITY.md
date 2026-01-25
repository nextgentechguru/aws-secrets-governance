# Security Policy

## Supported Versions

We release patches for security vulnerabilities for the following versions:

| Version | Supported          |
| ------- | ------------------ |
| main    | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, please report them via one of the following methods:

### Option 1: GitHub Security Advisories (Preferred)

1. Go to the [Security tab](https://github.com/nextgentechguru/aws-secrets-governance/security)
2. Click "Report a vulnerability"
3. Fill out the advisory form with details

### Option 2: Email

Send an email to: **siddharthkaul@gmail.com**

Include:
- Description of the vulnerability
- Steps to reproduce
- Potential impact
- Suggested fix (if any)

### What to Expect

- **Initial Response:** Within 48 hours
- **Status Update:** Within 5 business days
- **Fix Timeline:** Varies based on severity (see below)

### Severity Levels

| Severity | Example | Response Time | Fix Timeline |
|----------|---------|---------------|--------------|
| **Critical** | Hardcoded AWS credentials in code | < 24 hours | < 48 hours |
| **High** | IAM policy grants excessive permissions | < 48 hours | < 1 week |
| **Medium** | Missing input validation | < 1 week | < 2 weeks |
| **Low** | Information disclosure | < 2 weeks | < 1 month |

## Security Best Practices

When using this project:

### 1. Credentials Management

- **Never** hardcode AWS credentials in code
- Use IAM roles for EC2/Lambda/ECS
- Use AWS CLI profiles or environment variables
- Rotate credentials regularly

### 2. IAM Least Privilege

Review IAM policies created by this solution:
- Remediation role can only delete secrets (not read values)
- EventBridge role can only invoke SSM (not modify)
- Tagging enforcement policy only denies creation (not all actions)

### 3. Secrets Recovery

- Production secrets: 30-day recovery window (default)
- Verify `RecoveryWindowInDays` is set appropriately
- Test recovery process: `aws secretsmanager restore-secret --secret-id <arn>`

### 4. Audit Trail

Enable CloudTrail for compliance:
```bash
aws cloudtrail create-trail \
  --name secrets-governance-audit \
  --s3-bucket-name your-audit-bucket
```

### 5. Tag Validation

Ensure tags cannot be removed:
```json
{
  "Effect": "Deny",
  "Action": "secretsmanager:UntagResource",
  "Resource": "*",
  "Condition": {
    "ForAnyValue:StringEquals": {
      "aws:TagKeys": ["owner-team", "environment", "cost-center"]
    }
  }
}
```

## Known Security Considerations

### 1. Config Rule Evaluation Delay

**Issue:** Config rules evaluate periodically (not real-time).
- Unused secrets may not be flagged immediately.
- Delay can be up to 24 hours.

**Mitigation:** Use CloudWatch Events for real-time detection (custom Lambda).

### 2. Recovery Window Bypass

**Issue:** Admins can force-delete secrets without recovery window.
- `DeleteSecret` with `ForceDeleteWithoutRecovery=true`

**Mitigation:** Use SCPs to deny force deletion in production accounts:
```json
{
  "Effect": "Deny",
  "Action": "secretsmanager:DeleteSecret",
  "Resource": "*",
  "Condition": {
    "StringEquals": {
      "secretsmanager:ForceDeleteWithoutRecovery": "true"
    }
  }
}
```

### 3. EventBridge Rule Tampering

**Issue:** Users with `events:PutRule` can disable governance rules.

**Mitigation:** Restrict `events:DeleteRule` and `events:DisableRule`:
```json
{
  "Effect": "Deny",
  "Action": ["events:DeleteRule", "events:DisableRule"],
  "Resource": "arn:aws:events:*:*:rule/secrets-governance-*"
}
```

## Vulnerability Disclosure Policy

When a vulnerability is confirmed:

1. **Private Fix:** We develop and test a fix privately
2. **Security Advisory:** We publish a GitHub Security Advisory
3. **Coordinated Disclosure:** We notify affected users (if applicable)
4. **Public Release:** Fix is released with credit to reporter
5. **CVE Assignment:** For critical vulnerabilities, we request a CVE ID

## Security Credits

We recognize security researchers who responsibly disclose vulnerabilities:

<!-- List will be maintained here -->
- None yet (help us improve security!)

## Scope

### In Scope

- Hardcoded credentials
- Excessive IAM permissions
- Injection vulnerabilities
- Data leakage
- Authentication/authorization bypasses

### Out of Scope

- Social engineering
- Physical attacks
- Denial of Service (DoS)
- Issues in third-party dependencies (report to them directly)
- Issues requiring impractical user interaction

## Additional Resources

- [AWS IAM Best Practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)
- [AWS Secrets Manager Security](https://docs.aws.amazon.com/secretsmanager/latest/userguide/security.html)
- [OWASP Top 10](https://owasp.org/www-project-top-ten/)

---

Thank you for helping keep this project secure! 🔒
