# Release Process Documentation

## Multi-Tenant Android Creator Platform

**Document Version:** 1.0  
**Last Updated:** 2026-02-14  
**Owner:** Release Engineering Team

---

## Table of Contents

1. [Release Overview](#release-overview)
2. [Versioning Strategy](#versioning-strategy)
3. [Release Branch Strategy](#release-branch-strategy)
4. [Release Types](#release-types)
5. [Release Workflow](#release-workflow)
6. [Hotfix Procedures](#hotfix-procedures)
7. [Mobile App Release](#mobile-app-release)
8. [Feature Flag Strategy](#feature-flag-strategy)
9. [Release Checklists](#release-checklists)
10. [Post-Release Activities](#post-release-activities)

---

## Release Overview

### Release Cadence

| Release Type | Frequency | Lead Time | Audience |
|--------------|-----------|-----------|----------|
| Major | Quarterly | 4 weeks | All users |
| Minor | Bi-weekly | 1 week | All users |
| Patch | As needed | 1 day | All users |
| Hotfix | Emergency | 2-4 hours | All users |

### Release Lifecycle

```
┌─────────────┐   ┌─────────────┐   ┌─────────────┐   ┌─────────────┐
│   Feature   │ → │   Develop   │ → │   Stage     │ → │  Release    │
│   Branch    │   │   Branch    │   │   Branch    │   │   Branch    │
└─────────────┘   └─────────────┘   └─────────────┘   └─────────────┘
      │                 │                 │                 │
      ▼                 ▼                 ▼                 ▼
┌─────────────┐   ┌─────────────┐   ┌─────────────┐   ┌─────────────┐
│ Local Dev   │   │ CI Tests    │   │ QA Testing  │   │ Production  │
│ Unit Tests  │   │ Integration │   │ UAT         │   │ Deployment  │
└─────────────┘   └─────────────┘   └─────────────┘   └─────────────┘
```

---

## Versioning Strategy

### Semantic Versioning (SemVer)

Format: `MAJOR.MINOR.PATCH`

```
1.2.3
│ │ │
│ │ └── Patch: Bug fixes, security patches
│ └──── Minor: New features (backward compatible)
└────── Major: Breaking changes
```

### Version Examples

| Version | Type | Description |
|---------|------|-------------|
| 1.0.0 | Major | Initial production release |
| 1.1.0 | Minor | New content upload feature |
| 1.1.1 | Patch | Fix upload progress bug |
| 2.0.0 | Major | Breaking API changes |

### Version Components

```json
{
  "version": "1.2.3",
  "version_code": 10203,
  "release_date": "2026-02-14",
  "components": {
    "backend": "1.2.3",
    "landing": "1.2.1",
    "android": "1.2.0"
  }
}
```

### Mobile App Versioning

```groovy
// build.gradle (Module: app)
android {
    defaultConfig {
        versionCode 10203  // Increment for each release
        versionName "1.2.3"
        
        // Breaking change detection
        buildConfigField "int", "MIN_API_VERSION", "10000"
    }
}
```

### API Versioning

```
/api/v1/content      # Current stable
/api/v2/content      # Beta (new features)
/api/v1.2/content    # Deprecated (sunset date: 2026-06-01)
```

---

## Release Branch Strategy

### Git Flow Workflow

```
main (production)
 │
 ├── release/1.2.0 ──→ tag: v1.2.0
 │     │
 │     ├── feature/content-upload
 │     ├── feature/payment-webhook
 │     └── bugfix/auth-timeout
 │
 ├── release/1.1.0 ──→ tag: v1.1.0
 │
 develop (integration)
 │
 ├── feature/user-profile
 ├── feature/analytics
 └── hotfix/1.0.1 ──→ tag: v1.0.1 (cherry-pick to main)
```

### Branch Naming Conventions

| Branch Type | Pattern | Example |
|-------------|---------|---------|
| Feature | `feature/<description>` | `feature/mpesa-stk-push` |
| Bugfix | `bugfix/<description>` | `bugfix/login-redirect` |
| Hotfix | `hotfix/<version>` | `hotfix/1.0.1` |
| Release | `release/<version>` | `release/1.2.0` |
| Support | `support/<version>` | `support/1.0.x` |

### Branch Protection Rules

```yaml
# .github/settings.yml
branches:
  - name: main
    protection:
      required_pull_request_reviews:
        required_approving_review_count: 2
        require_code_owner_reviews: true
      required_status_checks:
        strict: true
        contexts:
          - "CI / Test"
          - "CI / Security Scan"
      enforce_admins: false
      restrictions: null

  - name: release/*
    protection:
      required_pull_request_reviews:
        required_approving_review_count: 1
      required_status_checks:
        contexts:
          - "CI / Test"
```

---

## Release Types

### 1. Standard Release

**Trigger:** Scheduled sprint completion

```bash
# 1. Create release branch from develop
git checkout develop
git pull origin develop
git checkout -b release/1.2.0

# 2. Update version numbers
./scripts/bump-version.sh 1.2.0

# 3. Update CHANGELOG.md
./scripts/generate-changelog.sh

# 4. Commit version bump
git add .
git commit -m "chore(release): prepare v1.2.0"

# 5. Create PR to main
git push origin release/1.2.0
# Create PR via GitHub UI
```

### 2. Emergency Hotfix

**Trigger:** Critical production issue

```bash
# 1. Create hotfix branch from main
git checkout main
git pull origin main
git checkout -b hotfix/1.2.1

# 2. Apply fix
git cherry-pick <commit-hash>  # Or manually fix

# 3. Update version
./scripts/bump-version.sh 1.2.1

# 4. Commit
git add .
git commit -m "fix: resolve critical issue

Fixes: PROD-1234"

# 5. Create PRs to main AND develop
git push origin hotfix/1.2.1

# After merge to main:
git checkout main
git pull origin main
git tag -a v1.2.1 -m "Hotfix v1.2.1"
git push origin v1.2.1

# Merge to develop
git checkout develop
git merge main
git push origin develop
```

### 3. Security Release

**Trigger:** Security vulnerability discovered

```bash
# 1. Create private security branch
git checkout -b security/fix-cve-2026-XXXX

# 2. Apply security fix
# (Coordinated with security team)

# 3. Prepare advisory
./scripts/create-security-advisory.sh

# 4. Release on coordinated date
git checkout -b hotfix/1.2.2-security
git cherry-pick <security-fix>

# 5. Fast-track deployment
./scripts/deploy-hotfix.sh 1.2.2

# 6. Notify users
./scripts/notify-security-release.sh
```

---

## Release Workflow

### Pre-Release Phase

```yaml
release_pipeline:
  stages:
    - prepare
    - build
    - test
    - stage
    - approve
    - deploy
    - verify
```

### Step-by-Step Workflow

#### Week 1: Planning

- [ ] Create release plan document
- [ ] Identify scope and features
- [ ] Assign release owner
- [ ] Schedule code freeze date
- [ ] Book deployment window

#### Week 2: Development

- [ ] Feature development complete
- [ ] All PRs merged to develop
- [ ] Integration tests passing
- [ ] Performance baseline established

#### Week 3: Stabilization

- [ ] Create release branch
- [ ] Version bump
- [ ] QA testing begins
- [ ] Bug fixes cherry-picked
- [ ] Security scan completed

#### Week 4: Release

Day 1-2: Staging
```bash
# Deploy to staging
./scripts/deploy-to-staging.sh release/1.2.0

# QA sign-off
# Regression testing
# Performance testing
# Security validation
```

Day 3: Approval
```bash
# Go/No-go meeting
# Stakeholder approval
# Final checklists
```

Day 4: Production
```bash
# Deploy to production
./scripts/deploy-to-production.sh v1.2.0

# Monitor for 4 hours
# Smoke tests
# Verify metrics
```

Day 5: Post-Release
```bash
# 24-hour monitoring
# Customer feedback review
# Incident retrospective
# Documentation update
```

### Automated Release Script

```bash
#!/bin/bash
# release.sh - Automated release workflow

set -euo pipefail

VERSION="${1}"
RELEASE_TYPE="${2:-minor}"  # major, minor, patch, hotfix

echo "🚀 Starting ${RELEASE_TYPE} release: v${VERSION}"

# Validate version format
if [[ ! $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "❌ Invalid version format. Use semantic versioning (e.g., 1.2.3)"
  exit 1
fi

# Check current branch
CURRENT_BRANCH=$(git branch --show-current)
if [ "$RELEASE_TYPE" = "hotfix" ]; then
  if [ "$CURRENT_BRANCH" != "main" ]; then
    echo "❌ Hotfix must be created from main branch"
    exit 1
  fi
else
  if [ "$CURRENT_BRANCH" != "develop" ]; then
    echo "❌ Release must be created from develop branch"
    exit 1
  fi
fi

# Update versions
echo "📦 Updating version numbers..."
./scripts/bump-version.sh "${VERSION}"

# Generate changelog
echo "📝 Generating changelog..."
./scripts/generate-changelog.sh "${VERSION}"

# Run tests
echo "🧪 Running tests..."
./scripts/run-all-tests.sh
if [ $? -ne 0 ]; then
  echo "❌ Tests failed. Release aborted."
  exit 1
fi

# Create release branch
BRANCH_NAME="release/${VERSION}"
if [ "$RELEASE_TYPE" = "hotfix" ]; then
  BRANCH_NAME="hotfix/${VERSION}"
fi

echo "🌿 Creating branch: ${BRANCH_NAME}"
git checkout -b "${BRANCH_NAME}"

# Commit version changes
git add .
git commit -m "chore(release): prepare v${VERSION}"

# Push branch
git push origin "${BRANCH_NAME}"

echo ""
echo "✅ Release preparation complete!"
echo ""
echo "Next steps:"
echo "1. Create PR: https://github.com/mcccp/platform/compare/main...${BRANCH_NAME}"
echo "2. Complete QA testing"
echo "3. Get approval from release manager"
echo "4. Merge PR and tag release"
echo ""
echo "After merge, run:"
echo "  git checkout main && git pull"
echo "  git tag -a v${VERSION} -m 'Release v${VERSION}'"
echo "  git push origin v${VERSION}"
```

---

## Hotfix Procedures

### Hotfix Severity Levels

| Level | Impact | Response Time | Example |
|-------|--------|---------------|---------|
| P1 | Platform down | 30 minutes | Payment system failure |
| P2 | Major feature broken | 2 hours | Login not working |
| P3 | Minor issue | 24 hours | UI glitch |

### P1 Hotfix Procedure

```bash
# 0. Alert on-call engineer
# PagerDuty automatically notifies

# 1. Acknowledge incident
# In PagerDuty or Slack

# 2. Create hotfix branch
git checkout main
git pull origin main
git checkout -b hotfix/critical-fix

# 3. Apply minimal fix
# Edit files...

# 4. Fast-track test
./scripts/run-smoke-tests.sh

# 5. Deploy directly to production
./scripts/deploy-hotfix.sh

# 6. Verify fix
curl -sf https://api.mcccp.io/health

# 7. Merge to main and develop
git checkout main
git merge hotfix/critical-fix
git push origin main

git checkout develop
git merge main
git push origin develop

# 8. Tag release
git tag -a v1.2.1-hotfix -m "Critical hotfix"
git push origin v1.2.1-hotfix

# 9. Post-mortem (within 24 hours)
```

### Hotfix Decision Matrix

```
                    ┌─────────────────────────────────────┐
                    │    Is the issue in production?      │
                    └──────────────┬──────────────────────┘
                                   │
                    ┌──────────────┴──────────────┐
                    │                             │
                   YES                           NO
                    │                             │
                    ▼                             ▼
        ┌───────────────────────┐      ┌────────────────────┐
        │ Is it causing outages │      │ Fix in develop     │
        │ or data loss?         │      │ Normal release     │
        └───────────┬───────────┘      └────────────────────┘
                    │
        ┌───────────┴───────────┐
        │                       │
       YES                      NO
        │                       │
        ▼                       ▼
┌───────────────────┐  ┌───────────────────┐
│ HOTFIX PROCEDURE  │  │ Fix in release    │
│ - Skip QA         │  │ branch            │
│ - Direct deploy   │  │ - Normal QA       │
│ - Immediate       │  │ - Scheduled       │
└───────────────────┘  └───────────────────┘
```

---

## Mobile App Release

### Release Channels

| Channel | Purpose | Rollout Speed | Audience |
|---------|---------|---------------|----------|
| Internal | Dev testing | Immediate | Team only |
| Alpha | Feature testing | Immediate | Select users |
| Beta | Pre-release | 1-2 days | 5% of users |
| Production | General availability | 1-7 days | 100% of users |

### Mobile Release Workflow

```
┌──────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐
│   Build      │ → │   Internal   │ → │    Beta      │ → │  Production  │
│              │   │   Testing    │   │   (5%)       │   │  (Phased)    │
└──────────────┘   └──────────────┘   └──────────────┘   └──────────────┘
      │                  │                  │                  │
      ▼                  ▼                  ▼                  ▼
  CI/CD Build      QA Sign-off        24hr Monitor      7-day Rollout
  Version Bump     Crash Check        Metrics OK        Full Release
```

### Mobile Release Checklist

#### Pre-Build

- [ ] Version code bumped in `build.gradle`
- [ ] Version name matches release tag
- [ ] `CHANGELOG.md` updated with mobile changes
- [ ] Feature flags configured for this version
- [ ] Analytics events verified
- [ ] ProGuard/R8 rules updated (if needed)
- [ ] Permissions reviewed
- [ ] Dependencies updated and audited

#### Build

- [ ] Debug build passes
- [ ] Release build passes
- [ ] APK/AAB signed with release keystore
- [ ] Build reproducible (same output from same commit)

#### Testing

- [ ] Unit tests: 100% pass
- [ ] Integration tests: 100% pass
- [ ] UI tests: 100% pass
- [ ] Manual QA sign-off
- [ ] Performance tests pass
- [ ] Battery usage acceptable
- [ ] Memory leaks checked

#### Release

- [ ] Release notes prepared
- [ ] Screenshots updated
- [ ] Store listing updated
- [ ] Privacy policy link verified
- [ ] Content rating accurate
- [ ] In-app products configured

#### Post-Release

- [ ] Crash rate < 0.1%
- [ ] ANR rate < 0.5%
- [ ] Rollout progressing normally
- [ ] No spike in support tickets
- [ ] Feature adoption tracking enabled

### Mobile Release Script

```bash
#!/bin/bash
# release-mobile.sh

set -euo pipefail

VERSION="${1}"
VERSION_CODE="${2}"
CHANNEL="${3:-internal}"  # internal, alpha, beta, production
ROLLOUT_PERCENTAGE="${4:-1}"

echo "📱 Releasing Mobile App v${VERSION} (${VERSION_CODE})"

# Update version
echo "Updating version..."
sed -i "s/versionCode .*/versionCode ${VERSION_CODE}/" android/app/build.gradle
sed -i "s/versionName .*/versionName \"${VERSION}\"/" android/app/build.gradle

# Build
echo "Building release..."
cd android
./gradlew clean
./gradlew assembleRelease
./gradlew bundleRelease

# Sign
echo "Signing APK..."
jarsigner -verbose \
  -sigalg SHA256withRSA \
  -digestalg SHA-256 \
  -keystore ${KEYSTORE_PATH} \
  -storepass ${KEYSTORE_PASSWORD} \
  app/build/outputs/apk/release/app-release-unsigned.apk \
  mcccp

zipalign -v 4 \
  app/build/outputs/apk/release/app-release-unsigned.apk \
  app/build/outputs/apk/release/mcccp-${VERSION}.apk

# Upload to Play Store
echo "Uploading to ${CHANNEL}..."
case $CHANNEL in
  internal)
    fastlane upload_internal \
      apk:app/build/outputs/apk/release/mcccp-${VERSION}.apk \
      version_code:${VERSION_CODE}
    ;;
  alpha)
    fastlane upload_alpha \
      apk:app/build/outputs/apk/release/mcccp-${VERSION}.apk \
      version_code:${VERSION_CODE}
    ;;
  beta)
    fastlane upload_beta \
      aab:app/build/outputs/bundle/release/app-release.aab \
      version_code:${VERSION_CODE}
    ;;
  production)
    fastlane upload_production \
      aab:app/build/outputs/bundle/release/app-release.aab \
      version_code:${VERSION_CODE} \
      rollout:${ROLLOUT_PERCENTAGE}
    ;;
esac

echo "✅ Mobile release complete!"
echo "Track rollout at: https://play.google.com/console"
```

### Phased Rollout Strategy

```
Day 1:  10% of users
Day 2:  25% of users (if no issues)
Day 3:  50% of users (if no issues)
Day 4:  75% of users (if no issues)
Day 5:  100% of users (if no issues)

Automatic rollback triggers:
- Crash rate > 1%
- ANR rate > 2%
- Login failure rate > 5%
- Payment failure rate > 10%
```

---

## Feature Flag Strategy

### Feature Flag Levels

| Level | Scope | Use Case | System |
|-------|-------|----------|--------|
| System | Global platform | Emergency killswitch | Database |
| Tenant | Per creator | Beta features | Database + Cache |
| User | Per user | A/B testing | Database + Cache |
| Session | Current session | Debugging | Session/Local |

### Feature Flag Configuration

```json
{
  "feature_flags": {
    "new_upload_ui": {
      "enabled": true,
      "rollout_percentage": 50,
      "allowed_tenants": ["tenant-uuid-1", "tenant-uuid-2"],
      "allowed_users": [],
      "start_date": "2026-02-01",
      "end_date": null,
      "description": "New content upload interface"
    },
    "mpesa_stk_push": {
      "enabled": true,
      "rollout_percentage": 100,
      "dependencies": ["payments_enabled"],
      "kill_switch": true,
      "description": "MPesa STK Push payments"
    }
  }
}
```

### Feature Flag Implementation

```python
# backend/feature_flags.py
from functools import lru_cache
import json
from typing import Dict, Any

class FeatureFlagManager:
    def __init__(self, redis_client, db_session):
        self.redis = redis_client
        self.db = db_session
    
    @lru_cache(maxsize=128)
    def get_flag(self, flag_name: str, tenant_id: str = None, user_id: str = None) -> bool:
        """Check if a feature flag is enabled."""
        
        # Check Redis cache first
        cache_key = f"flag:{flag_name}:{tenant_id}:{user_id}"
        cached = self.redis.get(cache_key)
        if cached:
            return json.loads(cached)
        
        # Get flag config from database
        flag = self.db.query(FeatureFlag).filter_by(name=flag_name).first()
        if not flag or not flag.enabled:
            return False
        
        # Check rollout percentage
        if flag.rollout_percentage < 100:
            # Hash user_id to determine if in rollout group
            import hashlib
            hash_val = int(hashlib.md5(f"{flag_name}:{user_id}".encode()).hexdigest(), 16)
            if (hash_val % 100) >= flag.rollout_percentage:
                return False
        
        # Check tenant allowlist
        if flag.allowed_tenants and tenant_id not in flag.allowed_tenants:
            return False
        
        # Check user allowlist
        if flag.allowed_users and user_id not in flag.allowed_users:
            return False
        
        # Check date constraints
        from datetime import datetime
        if flag.start_date and datetime.now() < flag.start_date:
            return False
        if flag.end_date and datetime.now() > flag.end_date:
            return False
        
        result = True
        
        # Cache result for 5 minutes
        self.redis.setex(cache_key, 300, json.dumps(result))
        
        return result
    
    def kill_switch(self, flag_name: str):
        """Emergency disable of a feature."""
        flag = self.db.query(FeatureFlag).filter_by(name=flag_name).first()
        if flag:
            flag.enabled = False
            flag.kill_switch_activated = True
            self.db.commit()
            
            # Clear cache
            self.redis.delete(f"flag:{flag_name}:*")
```

### Feature Flag Usage

```python
# In your service code
@app.post("/content/upload")
async def upload_content(
    request: Request,
    flag_manager: FeatureFlagManager = Depends(get_flag_manager)
):
    tenant_id = request.state.tenant_id
    user_id = request.state.user_id
    
    if flag_manager.get_flag("new_upload_ui", tenant_id, user_id):
        # Use new upload implementation
        return await upload_v2(request)
    else:
        # Use old upload implementation
        return await upload_v1(request)
```

### Feature Flag Lifecycle

```
1. Development (local only)
   flag: disabled for all
   
2. Internal Testing (team only)
   flag: enabled for specific users
   
3. Staging (QA testing)
   flag: enabled for staging environment
   
4. Beta (limited users)
   flag: 5% rollout, specific tenants
   
5. General Availability
   flag: 100% rollout
   
6. Cleanup (after 2 weeks stable)
   flag: removed from code
```

---

## Release Checklists

### Major Release Checklist

#### 4 Weeks Before

- [ ] Release kickoff meeting
- [ ] Scope finalized and documented
- [ ] Release branch created
- [ ] Feature freeze date announced
- [ ] QA resources allocated
- [ ] Deployment window scheduled

#### 2 Weeks Before

- [ ] All features merged to release branch
- [ ] Integration tests passing
- [ ] Documentation updated
- [ ] Migration scripts ready
- [ ] Rollback plan documented

#### 1 Week Before

- [ ] Code freeze in effect
- [ ] QA testing complete
- [ ] Performance testing complete
- [ ] Security review complete
- [ ] Release notes finalized

#### Day of Release

- [ ] Pre-deployment checklist complete
- [ ] Database backup verified
- [ ] Stakeholders notified
- [ ] On-call engineer ready
- [ ] Deploy to staging final check
- [ ] :white_check_mark: GO/NO-GO decision
- [ ] Deploy to production
- [ ] Smoke tests pass
- [ ] Monitoring for 4 hours

#### Post-Release

- [ ] 24-hour monitoring complete
- [ ] Metrics review
- [ ] Customer feedback reviewed
- [ ] Incident retrospective (if any)
- [ ] Lessons learned documented

### Minor Release Checklist

- [ ] Features merged to develop
- [ ] Tests passing
- [ ] CHANGELOG updated
- [ ] Deploy to staging
- [ ] Quick QA smoke test
- [ ] Deploy to production
- [ ] Verify deployment

### Patch Release Checklist

- [ ] Bug fix committed
- [ ] Test for bug added
- [ ] Deploy to staging
- [ ] Deploy to production
- [ ] Verify fix

---

## Post-Release Activities

### Release Retrospective Template

```markdown
# Release Retrospective: v1.2.0

## Timeline
- Planned: 2026-02-14
- Actual: 2026-02-14
- Duration: 2 hours

## What Went Well
- 

## What Could Be Improved
- 

## Issues Encountered
| Issue | Severity | Resolution | Prevention |
|-------|----------|------------|------------|
| | | | |

## Metrics
- Deployment time: 
- Error rate post-deploy: 
- Rollback needed: Yes/No
- Customer tickets: 

## Action Items
- [ ] 
```

### Release Metrics to Track

| Metric | Target | Measurement |
|--------|--------|-------------|
| Lead Time | < 2 weeks | PR merged to production |
| Deployment Frequency | 2/week | Releases to production |
| Change Failure Rate | < 10% | Releases requiring rollback |
| MTTR | < 1 hour | Mean time to recovery |
| Deployment Duration | < 30 min | Time to deploy to production |

### Release Documentation

After each release, update:

1. **CHANGELOG.md** - User-facing changes
2. **docs/releases/v1.2.0.md** - Technical details
3. **Runbook updates** - Any procedure changes
4. **Architecture Decision Records** - Significant technical decisions

---

## Appendix

### A. Release Commands Reference

```bash
# Create release branch
git checkout develop && git pull
git checkout -b release/1.2.0

# Tag release
git tag -a v1.2.0 -m "Release v1.2.0"
git push origin v1.2.0

# Cherry-pick commit
git cherry-pick -x <commit-hash>

# View release history
git log --oneline --decorate --graph main...release/1.2.0

# Compare branches
git diff main..release/1.2.0 --stat
```

### B. Emergency Contacts

| Role | Contact | Escalation |
|------|---------|------------|
| Release Manager | release@mcccp.io | +1 hour |
| Platform Lead | platform@mcccp.io | +2 hours |
| CTO | cto@mcccp.io | +4 hours |

---

*End of Document*
