# Pull Request Review Guide

Quick reference for reviewing contributions to AWS Secrets Governance.

## Quick Review Checklist

Use this for every PR:

```markdown
## PR Review Checklist

- [ ] No hardcoded secrets/credentials
- [ ] IAM policies follow least privilege
- [ ] Code matches existing style
- [ ] README updated if needed
- [ ] Works with both CDK and Terraform (if applicable)
```

---

## Review Workflow

### Step 1: PR Arrives

GitHub will notify you via:
- Email
- GitHub notifications
- Slack (if configured)

### Step 2: Initial Triage (2 minutes)

Quick checks before deep review:

```bash
# Check PR metadata
- Size: Small (<100 lines) vs Large (>500 lines)
- Type: Bug fix / Feature / Docs
- CI Status: All checks passing?
```

**Decision:**
- ✅ Small + Passing → Proceed to review
- ⚠️ Large + Passing → Schedule longer review
- ❌ Any failing → Comment "Please fix CI checks first"

### Step 3: Review Code (10-30 minutes)

#### For CDK Changes

```bash
# Fetch PR branch
git fetch origin pull/ID/head:pr-ID
git checkout pr-ID

# Test locally
cd cdk
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cdk synth --all
```

**What to check:**

✅ Python code follows PEP 8
✅ Type hints present
✅ No hardcoded values (use config/context)
✅ IAM policies are least-privilege
✅ Comments explain "why", not "what"

#### For Terraform Changes

```bash
# Fetch PR branch
git fetch origin pull/ID/head:pr-ID
git checkout pr-ID

# Test locally
cd terraform
terraform init -backend=false
terraform validate
terraform fmt -check -recursive
```

**What to check:**

✅ HCL formatted correctly
✅ Variables have descriptions
✅ Outputs have descriptions
✅ Module references are correct
✅ No hardcoded values

#### For Documentation Changes

```bash
# Check for broken links
npx markdown-link-check docs/*.md

# Check formatting
npx markdownlint-cli2 "**/*.md"
```

**What to check:**

✅ No typos (use spell checker)
✅ Code examples work
✅ Links are not broken
✅ Screenshots are clear (if included)

### Step 4: Test Locally (5-15 minutes)

#### Quick Test (CDK)

```bash
cd cdk
source .venv/bin/activate
cdk synth --all > /dev/null && echo "✅ CDK synth passed"
```

#### Quick Test (Terraform)

```bash
cd terraform
terraform validate && echo "✅ Terraform validate passed"
```

#### Full Test (Optional, if high-risk change)

Deploy to AWS test account:

```bash
# CDK
cdk deploy --all --require-approval never

# Terraform
cd examples/single-account
terraform apply -auto-approve

# Clean up immediately
cdk destroy --all --force
# or
terraform destroy -auto-approve
```

### Step 5: Provide Feedback

#### Approval Comments

```markdown
✅ **Approved**

Great work! Changes look good:
- CDK synth passes
- IAM policies follow least privilege
- Documentation updated

Merging now.
```

#### Request Changes Comments

```markdown
⚠️ **Changes Requested**

Thanks for the contribution! A few items to address:

1. **Security:** IAM policy grants `s3:*` - please scope to specific actions
   - File: `cdk/stacks/governance.py:45`
   - Suggestion: Use `["s3:GetObject", "s3:PutObject"]`

2. **Code Quality:** Missing type hints
   - File: `cdk/stacks/detection.py:30`
   - Add: `def create_rule(self, config: Dict[str, Any]) -> None:`

3. **Testing:** Please add example usage to README

Let me know if you need help with any of these!
```

#### Minor Nitpicks (Non-Blocking)

```markdown
💡 **Minor Suggestions** (optional, can merge as-is)

- Consider renaming `var1` to `unused_threshold_days` for clarity
- Typo in README: "thier" → "their"

Feel free to address these in a follow-up PR if you prefer.

**Approved** ✅
```

### Step 6: Merge

**Merge Methods:**

| Method | When to Use | Result |
|--------|-------------|--------|
| **Squash and merge** | Most PRs (default) | Single commit in main |
| **Merge commit** | Feature branch with valuable history | All commits preserved |
| **Rebase and merge** | Never (disabled) | N/A |

**After Merge:**

- [ ] Delete branch (auto-deleted if enabled)
- [ ] Close related issues: "Closes #123"
- [ ] Thank contributor
- [ ] Add to release notes (if significant)

---

## Common Review Scenarios

### Scenario 1: First-Time Contributor (Typo Fix)

**PR:** Fixes typo in README.md

**Review Time:** 2 minutes

```markdown
Thanks for your first contribution! 🎉

✅ **Approved**

Typo fix looks good. Merging now.

Welcome to the project!
```

### Scenario 2: Feature Addition (New SNS Integration)

**PR:** Adds SNS notifications to governance stack

**Review Time:** 20-30 minutes

**Checklist:**

- [ ] Test CDK synth with new code
- [ ] Check IAM permissions for SNS
- [ ] Verify optional (doesn't break existing deployments)
- [ ] Confirm documentation updated
- [ ] Review cost impact

**Review Comment:**

```markdown
Great feature! A few items:

1. **IAM Policy:** SNS publish policy looks good ✅
2. **Testing:** CDK synth passes ✅
3. **Documentation:** Please add SNS setup steps to README
4. **Cost:** ~$0.50/month for SNS (acceptable) ✅

**Requesting changes** for documentation update.
```

### Scenario 3: Security Fix (IAM Policy Too Permissive)

**PR:** Fixes overly broad IAM policy

**Review Time:** 15 minutes

**Priority:** High (security-related)

**Checklist:**

- [ ] Verify new policy is least-privilege
- [ ] Test that functionality still works
- [ ] Check for breaking changes
- [ ] Consider backporting to older versions

**Review Comment:**

```markdown
🔒 **Security Fix - High Priority**

Excellent catch! The new policy is much better:

**Before:** `"Action": "secretsmanager:*"`
**After:** `"Action": ["secretsmanager:DescribeSecret", "secretsmanager:DeleteSecret"]`

✅ **Approved and merging immediately**

Thank you for improving security! 🙌
```

### Scenario 4: Large Refactor (Breaking Changes)

**PR:** Refactors detection stack to use custom resource

**Review Time:** 45-60 minutes

**Approach:**

1. Schedule dedicated review time
2. Test thoroughly in isolated AWS account
3. Request input from other maintainers (if any)
4. Document migration path

**Review Comment:**

```markdown
This is a significant change. I'll need more time to review thoroughly.

**Initial Thoughts:**

✅ Architecture improvement is sound
⚠️ Breaking change - needs migration guide
⚠️ Testing in AWS account required

**Next Steps:**

1. I'll test this in my AWS test account today
2. Please add migration guide to docs/
3. Consider releasing as v2.0 (breaking change)

Expected review completion: 2-3 business days
```

---

## Review Time Estimates

| PR Type | Lines Changed | Review Time | Merge Time |
|---------|---------------|-------------|------------|
| Typo fix | 1-10 | 2 min | Immediate |
| Documentation | 10-100 | 5-10 min | Same day |
| Bug fix | 50-200 | 15-20 min | 1-2 days |
| Small feature | 100-300 | 20-30 min | 2-3 days |
| Large feature | 300-1000 | 45-90 min | 3-5 days |
| Breaking change | Any | Hours | 1-2 weeks |

---

## Automated Checks (CI)

Before reviewing manually, wait for CI to pass:

### Required Checks

| Check | What It Does | Pass Criteria |
|-------|--------------|---------------|
| `cdk-validation` | Runs `cdk synth` | No errors |
| `terraform-validation` | Runs `terraform validate` | No errors |
| `security-scan` | Scans for secrets, vulnerabilities | No findings |
| `python-quality` | Linting, formatting | No critical issues |
| `docs-validation` | Markdown linting, link checking | No broken links |

### CI Failures - Common Causes

**CDK Validation Failed:**
```
Error: Missing required dependency
```
**Solution:** Ask contributor to add to `requirements.txt`

---

**Terraform Validation Failed:**
```
Error: Invalid resource attribute
```
**Solution:** Point to Terraform docs, suggest fix

---

**Security Scan Failed:**
```
Hardcoded secret detected: AWS_SECRET_ACCESS_KEY
```
**Solution:** **Block merge**. Ask to remove immediately.

---

**Python Quality Failed:**
```
Line too long (125 > 120)
```
**Solution:** Minor issue, can merge with note or ask to fix

---

## Communication Tips

### Good Review Comments

✅ **Specific:** "Line 45: This grants too many permissions"
✅ **Actionable:** "Please change `s3:*` to `s3:GetObject`"
✅ **Positive:** "Great work on the error handling!"

### Poor Review Comments

❌ **Vague:** "This doesn't look right"
❌ **Rude:** "Why would you do it this way?"
❌ **Demanding:** "Fix this now"

### Templates

**Welcoming First-Time Contributors:**
```markdown
Thanks for your first contribution! 🎉

A few items to address:
1. ...
2. ...

Let me know if you need help with any of these!
```

**Requesting Clarification:**
```markdown
Could you help me understand the reasoning behind [change]?

I'm wondering if [alternative approach] might be simpler.

Thoughts?
```

**Approving with Minor Suggestions:**
```markdown
✅ **Approved**

This looks great! A few optional suggestions:
- ...
- ...

Feel free to address these in a follow-up PR.

Merging now. Thanks! 🙌
```

---

## Tools

### GitHub CLI (Faster Reviews)

```bash
# List open PRs
gh pr list

# Checkout PR locally
gh pr checkout 123

# Add review comment
gh pr review 123 --comment --body "Looks good!"

# Approve PR
gh pr review 123 --approve

# Request changes
gh pr review 123 --request-changes --body "Please fix..."

# Merge PR
gh pr merge 123 --squash
```

### Browser Extensions

- **Refined GitHub:** Better GitHub UI
- **OctoLinker:** Navigate code references
- **GitHub Code Review:** Side-by-side diffs

---

## Handling Special Cases

### External Contributor Without AWS Account

**Problem:** Can't test deployment.

**Solution:**
1. Review code manually
2. You test in your AWS account
3. Merge if tests pass

### PR From Fork (No Write Access)

**Problem:** Can't run GitHub Actions on fork (security).

**Solution:**
1. Approve workflow run manually (Settings → Actions)
2. Or checkout locally and run tests

### Stale PR (>30 Days Old)

**Problem:** Original contributor stopped responding.

**Solutions:**
1. Ping contributor: "Still interested in this?"
2. If abandoned, close with note: "Closing due to inactivity. Feel free to reopen."
3. If valuable, take over: Create new PR with credit

---

## Post-Merge Checklist

After merging:

- [ ] Delete branch (auto if enabled)
- [ ] Close related issues
- [ ] Update release notes (if significant)
- [ ] Thank contributor
- [ ] Monitor for regressions (next 24 hours)

---

## Need Help?

If unsure about a PR:

1. **Ask for more context** from contributor
2. **Request second opinion** (if team grows)
3. **Test more thoroughly** in AWS account
4. **Sleep on it** for complex PRs

**When in doubt, ask questions rather than blocking.**

---

## References

- [GitHub PR Review Docs](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/reviewing-changes-in-pull-requests)
- [Google Engineering Practices](https://google.github.io/eng-practices/review/)
- [Conventional Comments](https://conventionalcomments.org/)

---

**Happy reviewing! 🔍**
