# Deployment Runbook

## Multi-Tenant Android Creator Platform

**Document Version:** 1.0  
**Last Updated:** 2026-02-14  
**Owner:** Platform Engineering Team

---

## Table of Contents

1. [Overview](#overview)
2. [Pre-Deployment Checklist](#pre-deployment-checklist)
3. [Deployment Strategy](#deployment-strategy)
4. [Component Deployment Procedures](#component-deployment-procedures)
5. [Post-Deployment Verification](#post-deployment-verification)
6. [Rollback Procedures](#rollback-procedures)
7. [Communication Plan](#communication-plan)
8. [Emergency Procedures](#emergency-procedures)

---

## Overview

This runbook provides step-by-step procedures for deploying the Multi-Tenant Android Creator Platform to production. It covers all deployment components including backend services, landing website, database migrations, object storage, CDN, and mobile app builds.

### Deployment Philosophy

- **Zero-downtime deployments** using blue-green strategy
- **Database migration safety** with backward compatibility
- **Gradual rollout** with automated health checks
- **Immediate rollback capability** on failure detection

### Deployment Components

| Component | Type | Strategy |
|-----------|------|----------|
| Backend API Services | Kubernetes | Blue-Green with HPA |
| Landing Website | Static (CDN) | Atomic deployment |
| Database Migrations | PostgreSQL | Online migrations |
| Object Storage | S3/MinIO | Background replication |
| CDN | CloudFront/Cloudflare | Cache invalidation |
| Mobile App | Google Play | Phased rollout |

---

## Pre-Deployment Checklist

### 1. Code Readiness

- [ ] All feature branches merged to `release/x.y.z`
- [ ] Version bumped in all services
- [ ] CHANGELOG.md updated
- [ ] All tests passing (CI/CD pipeline green)
- [ ] Security scan passed (Snyk/Trivy)
- [ ] Code review completed and approved

### 2. Infrastructure Readiness

- [ ] Kubernetes cluster capacity verified (>30% headroom)
- [ ] Database connections available
- [ ] Object storage quota checked
- [ ] CDN cache warmed (if needed)
- [ ] Monitoring alerts configured
- [ ] Backup jobs completed successfully

### 3. Database Readiness

- [ ] Migration scripts tested in staging
- [ ] Rollback scripts prepared
- [ ] Database backup completed (within 4 hours)
- [ ] Long-running query check (no locks expected)
- [ ] Replication lag < 1 second

### 4. Communication Readiness

- [ ] Deployment window announced (Slack #deployments)
- [ ] On-call engineer notified
- [ ] Stakeholders informed of maintenance window
- [ ] Rollback team on standby

### 5. Pre-Deployment Commands

```bash
# Verify cluster health
kubectl cluster-info
kubectl get nodes -o wide

# Check current deployment status
kubectl get deployments -n production
kubectl get pods -n production

# Verify database connectivity
psql $DATABASE_URL -c "SELECT version();"

# Check recent backup status
aws s3 ls s3://mcccp-backups/postgresql/ | tail -5

# Verify monitoring systems
kubectl get pods -n monitoring
curl -s https://status.mcccp.io/health
```

---

## Deployment Strategy

### Blue-Green Deployment

```
┌─────────────────────────────────────────────────────────────┐
│                    LOAD BALANCER                            │
│                     (Active: Green)                          │
└─────────────────────┬───────────────────────────────────────┘
                      │
        ┌─────────────┴─────────────┐
        │                           │
        ▼                           ▼
┌───────────────┐          ┌───────────────┐
│   Green       │          │     Blue      │
│  (Current)    │          │   (New)       │
│   v1.2.3      │          │   v1.3.0      │
│   3 replicas  │          │   3 replicas  │
└───────────────┘          └───────────────┘
     Active                    Standby
```

### Deployment Flow

```
1. Deploy Blue environment (new version)
   ├── Build and push Docker images
   ├── Deploy to Blue namespace
   ├── Run smoke tests on Blue
   └── Warm caches

2. Database migrations (if any)
   ├── Run backward-compatible migrations
   ├── Verify application compatibility
   └── Monitor for errors

3. Traffic switch
   ├── Gradual shift (10% → 50% → 100%)
   ├── Monitor error rates
   └── Automated rollback on threshold breach

4. Post-switch verification
   ├── Health checks pass
   ├── Business metrics stable
   └── Performance within SLA

5. Cleanup
   ├── Scale down Green (keep for 24h)
   ├── Archive logs
   └── Update documentation
```

---

## Component Deployment Procedures

### 1. Backend API Services

#### Prerequisites

```bash
# Set environment
export ENVIRONMENT=production
export VERSION=x.y.z
export NAMESPACE=production

# Verify Docker registry access
docker login registry.mcccp.io

# Pull deployment scripts
git checkout release/${VERSION}
```

#### Deployment Steps

```bash
#!/bin/bash
# deploy-backend.sh

set -euo pipefail

ENVIRONMENT="${ENVIRONMENT:-production}"
VERSION="${VERSION}"
NAMESPACE="${NAMESPACE:-production}"
DEPLOYMENT_COLOR="${DEPLOYMENT_COLOR:-blue}"

echo "=== Deploying Backend Services v${VERSION} ==="

# 1. Build and push images
echo "Building Docker images..."
docker build -t registry.mcccp.io/auth-service:${VERSION} ./services/auth
docker build -t registry.mcccp.io/content-service:${VERSION} ./services/content
docker build -t registry.mcccp.io/payment-service:${VERSION} ./services/payment
docker build -t registry.mcccp.io/tenant-service:${VERSION} ./services/tenant

docker push registry.mcccp.io/auth-service:${VERSION}
docker push registry.mcccp.io/content-service:${VERSION}
docker push registry.mcccp.io/payment-service:${VERSION}
docker push registry.mcccp.io/tenant-service:${VERSION}

# 2. Deploy to Blue environment
echo "Deploying to ${DEPLOYMENT_COLOR} environment..."
kubectl apply -k infrastructure/deployment/kubernetes-manifests/overlays/${DEPLOYMENT_COLOR}/

# Update image versions
kubectl set image deployment/auth-service \
  auth-service=registry.mcccp.io/auth-service:${VERSION} \
  -n ${NAMESPACE}

kubectl set image deployment/content-service \
  content-service=registry.mcccp.io/content-service:${VERSION} \
  -n ${NAMESPACE}

kubectl set image deployment/payment-service \
  payment-service=registry.mcccp.io/payment-service:${VERSION} \
  -n ${NAMESPACE}

kubectl set image deployment/tenant-service \
  tenant-service=registry.mcccp.io/tenant-service:${VERSION} \
  -n ${NAMESPACE}

# 3. Wait for rollout
echo "Waiting for rollout to complete..."
kubectl rollout status deployment/auth-service -n ${NAMESPACE} --timeout=300s
kubectl rollout status deployment/content-service -n ${NAMESPACE} --timeout=300s
kubectl rollout status deployment/payment-service -n ${NAMESPACE} --timeout=300s
kubectl rollout status deployment/tenant-service -n ${NAMESPACE} --timeout=300s

# 4. Run smoke tests
echo "Running smoke tests..."
./scripts/smoke-tests.sh ${DEPLOYMENT_COLOR}

# 5. Switch traffic
echo "Switching traffic to ${DEPLOYMENT_COLOR}..."
kubectl patch service api-gateway -n ${NAMESPACE} -p \
  '{"spec":{"selector":{"version":"'${DEPLOYMENT_COLOR}'"}}}'

# 6. Verify
echo "Verifying deployment..."
sleep 10
curl -sf https://api.mcccp.io/health || exit 1

echo "=== Backend deployment completed successfully ==="
```

#### Health Check Endpoints

| Service | Endpoint | Expected Response |
|---------|----------|-------------------|
| Auth Service | `/health` | `{"status": "healthy", "version": "x.y.z"}` |
| Content Service | `/health` | `{"status": "healthy", "version": "x.y.z"}` |
| Payment Service | `/health` | `{"status": "healthy", "version": "x.y.z"}` |
| Tenant Service | `/health` | `{"status": "healthy", "version": "x.y.z"}` |

### 2. Landing Website

#### Deployment Steps

```bash
#!/bin/bash
# deploy-landing.sh

set -euo pipefail

VERSION="${VERSION}"

echo "=== Deploying Landing Website v${VERSION} ==="

# 1. Build static site
cd landing-site
npm ci
npm run build

# 2. Upload to S3 with version prefix
echo "Uploading to S3..."
aws s3 sync out/ s3://mcccp-landing-site/${VERSION}/ \
  --delete \
  --cache-control "max-age=31536000,immutable"

# 3. Upload to root (atomic)
echo "Updating root deployment..."
aws s3 sync s3://mcccp-landing-site/${VERSION}/ s3://mcccp-landing-site/ \
  --delete

# 4. Invalidate CDN cache
echo "Invalidating CDN cache..."
aws cloudfront create-invalidation \
  --distribution-id ${CLOUDFRONT_DISTRIBUTION_ID} \
  --paths "/*"

# 5. Verify
echo "Verifying deployment..."
curl -sf https://mcccp.io/ | grep -q "${VERSION}" || exit 1

echo "=== Landing website deployment completed ==="
```

### 3. Database Migrations

#### Safety Principles

1. **Backward Compatibility**: Migrations must not break running application
2. **Idempotent Operations**: Migrations can be safely re-run
3. **Transaction Safety**: Each migration is wrapped in a transaction
4. **Rollback Scripts**: Every migration has a corresponding rollback

#### Migration Procedure

```bash
#!/bin/bash
# deploy-migrations.sh

set -euo pipefail

ENVIRONMENT="${ENVIRONMENT:-production}"
VERSION="${VERSION}"

echo "=== Running Database Migrations ==="

# 1. Create backup before migration
echo "Creating pre-migration backup..."
./scripts/backup-database.sh pre-migration-${VERSION}

# 2. Check migration status
echo "Checking current migration status..."
cd infrastructure/deployment/migration-scripts
alembic current

# 3. Run migrations in dry-run mode first
echo "Running migration dry-run..."
alembic upgrade head --sql > /tmp/migration-${VERSION}.sql

# Review the SQL
echo "Review migration SQL at /tmp/migration-${VERSION}.sql"
read -p "Press Enter to continue or Ctrl+C to abort..."

# 4. Execute migrations
echo "Executing migrations..."
alembic upgrade head

# 5. Verify
echo "Verifying migrations..."
alembic current
psql ${DATABASE_URL} -c "\dt" | grep -c " migrated_tables"

echo "=== Database migrations completed ==="
```

#### Migration Best Practices

```sql
-- Example: Add column with default (safe migration)
-- Step 1: Add nullable column
ALTER TABLE users ADD COLUMN notification_preferences JSONB;

-- Step 2: Backfill data (in batches)
UPDATE users 
SET notification_preferences = '{"email": true, "push": true}'
WHERE notification_preferences IS NULL;

-- Step 3: Make non-nullable (in next deployment)
-- ALTER TABLE users ALTER COLUMN notification_preferences SET NOT NULL;
```

### 4. Object Storage Configuration

```bash
#!/bin/bash
# deploy-storage.sh

set -euo pipefail

echo "=== Configuring Object Storage ==="

# 1. Verify bucket policies
echo "Applying bucket policies..."
aws s3api put-bucket-policy \
  --bucket mcccp-content \
  --policy file://infrastructure/deployment/terraform/s3-content-policy.json

# 2. Update lifecycle policies
echo "Configuring lifecycle policies..."
aws s3api put-bucket-lifecycle-configuration \
  --bucket mcccp-content \
  --lifecycle-configuration file://infrastructure/deployment/terraform/s3-lifecycle.json

# 3. Configure CORS
echo "Configuring CORS..."
aws s3api put-bucket-cors \
  --bucket mcccp-content \
  --cors-configuration file://infrastructure/deployment/terraform/s3-cors.json

# 4. Verify cross-region replication (if enabled)
echo "Verifying replication status..."
aws s3api get-bucket-replication \
  --bucket mcccp-content

echo "=== Object storage configuration completed ==="
```

### 5. CDN Configuration

```bash
#!/bin/bash
# deploy-cdn.sh

set -euo pipefail

echo "=== Configuring CDN ==="

# 1. Update CloudFront distribution
echo "Updating CloudFront distribution..."
aws cloudfront update-distribution \
  --distribution-config file://infrastructure/deployment/terraform/cloudfront-config.json \
  --id ${CLOUDFRONT_DISTRIBUTION_ID}

# 2. Wait for distribution deployment
echo "Waiting for distribution deployment..."
aws cloudfront wait distribution-deployed \
  --id ${CLOUDFRONT_DISTRIBUTION_ID}

# 3. Verify edge locations
echo "Verifying edge locations..."
curl -I https://cdn.mcccp.io/health

echo "=== CDN configuration completed ==="
```

### 6. Mobile App Release

#### Pre-Release Checklist

- [ ] Version code bumped in `build.gradle`
- [ ] Version name matches release tag
- [ ] Release notes prepared
- [ ] Feature flags configured
- [ ] Crashlytics enabled
- [ ] Analytics events verified

#### Release Steps

```bash
#!/bin/bash
# deploy-mobile.sh

set -euo pipefail

VERSION="${VERSION}"
VERSION_CODE="${VERSION_CODE}"

echo "=== Building Mobile App v${VERSION} (${VERSION_CODE}) ==="

# 1. Build release APK
cd android
./gradlew assembleRelease

# 2. Sign APK
echo "Signing APK..."
jarsigner -verbose \
  -sigalg SHA256withRSA \
  -digestalg SHA-256 \
  -keystore ${KEYSTORE_PATH} \
  -storepass ${KEYSTORE_PASSWORD} \
  app/build/outputs/apk/release/app-release-unsigned.apk \
  mcccp

# 3. Align APK
echo "Aligning APK..."
zipalign -v 4 \
  app/build/outputs/apk/release/app-release-unsigned.apk \
  app/build/outputs/apk/release/mcccp-${VERSION}.apk

# 4. Upload to Google Play (Internal Testing)
echo "Uploading to Google Play..."
fastlane deploy_internal \
  apk:app/build/outputs/apk/release/mcccp-${VERSION}.apk \
  version_code:${VERSION_CODE}

# 5. Promote to production (phased rollout)
echo "Promoting to production (10% rollout)..."
fastlane promote_to_production \
  rollout:0.1

echo "=== Mobile app release initiated ==="
echo "Monitor rollout at: https://play.google.com/console"
```

---

## Post-Deployment Verification

### 1. Automated Health Checks

```bash
#!/bin/bash
# post-deploy-verification.sh

set -euo pipefail

API_URL="https://api.mcccp.io"
LANDING_URL="https://mcccp.io"

echo "=== Post-Deployment Verification ==="

# 1. API Health Checks
echo "Checking API health..."
curl -sf ${API_URL}/health | jq -e '.status == "healthy"' || exit 1
curl -sf ${API_URL}/health/ready | jq -e '.ready == true' || exit 1

# 2. Service-specific checks
echo "Checking Auth Service..."
curl -sf ${API_URL}/auth/health | jq -e '.status == "healthy"' || exit 1

echo "Checking Content Service..."
curl -sf ${API_URL}/content/health | jq -e '.status == "healthy"' || exit 1

echo "Checking Payment Service..."
curl -sf ${API_URL}/payments/health | jq -e '.status == "healthy"' || exit 1

echo "Checking Tenant Service..."
curl -sf ${API_URL}/tenants/health | jq -e '.status == "healthy"' || exit 1

# 3. Database connectivity
echo "Checking database connectivity..."
curl -sf ${API_URL}/health/db | jq -e '.connected == true' || exit 1

# 4. Cache connectivity
echo "Checking cache connectivity..."
curl -sf ${API_URL}/health/cache | jq -e '.connected == true' || exit 1

# 5. Landing site
echo "Checking landing site..."
curl -sf ${LANDING_URL} > /dev/null || exit 1

# 6. Error rate check (last 5 minutes)
echo "Checking error rates..."
ERROR_RATE=$(curl -s "https://monitoring.mcccp.io/api/v1/query?query=rate(http_requests_total{status=~\"5..\"}[5m])" | jq '.data.result[0].value[1] // 0')
if (( $(echo "$ERROR_RATE > 0.01" | bc -l) )); then
  echo "ERROR: Error rate too high: ${ERROR_RATE}"
  exit 1
fi

# 7. Response time check
echo "Checking response times..."
RESPONSE_TIME=$(curl -w "%{time_total}" -o /dev/null -sf ${API_URL}/health)
if (( $(echo "$RESPONSE_TIME > 0.5" | bc -l) )); then
  echo "WARNING: Response time high: ${RESPONSE_TIME}s"
fi

echo "=== All verification checks passed ==="
```

### 2. Manual Verification Checklist

- [ ] Login with phone OTP works
- [ ] Content upload succeeds
- [ ] Payment flow completes (test transaction)
- [ ] Tenant configuration loads
- [ ] Push notifications delivered
- [ ] CDN serves content correctly
- [ ] Mobile app downloads content
- [ ] Search returns results

### 3. Monitoring Dashboard Review

Check the following dashboards:

1. **Grafana - Application Overview**
   - Request rate and latency
   - Error rate < 0.1%
   - Pod resource utilization

2. **Grafana - Database Metrics**
   - Connection pool usage < 80%
   - Query duration p95 < 100ms
   - Replication lag < 1s

3. **Grafana - Business Metrics**
   - Active users (no significant drop)
   - Transaction success rate > 99%
   - Content uploads succeeding

---

## Rollback Procedures

### 1. Automatic Rollback Triggers

The following conditions trigger automatic rollback:

| Metric | Threshold | Action |
|--------|-----------|--------|
| Error Rate | > 5% for 2 minutes | Immediate rollback |
| Response Time | p95 > 2s for 5 minutes | Immediate rollback |
| Pod Crash Loop | > 3 pods failing | Immediate rollback |
| Health Check | Fails 3 consecutive | Immediate rollback |
| Business Metric | > 20% drop in conversions | Alert + manual review |

### 2. Backend Services Rollback

```bash
#!/bin/bash
# rollback-backend.sh

set -euo pipefail

PREVIOUS_VERSION="${PREVIOUS_VERSION}"
NAMESPACE="${NAMESPACE:-production}"

echo "=== Rolling Back Backend Services ==="

# 1. Revert traffic to previous version
echo "Switching traffic back to green (v${PREVIOUS_VERSION})..."
kubectl patch service api-gateway -n ${NAMESPACE} -p \
  '{"spec":{"selector":{"version":"green"}}}'

# 2. Verify rollback
echo "Verifying rollback..."
sleep 10
curl -sf https://api.mcccp.io/health | jq -e '.version == "'${PREVIOUS_VERSION}'"' || exit 1

# 3. Scale down new version
echo "Scaling down blue deployment..."
kubectl scale deployment/auth-service-blue --replicas=0 -n ${NAMESPACE}
kubectl scale deployment/content-service-blue --replicas=0 -n ${NAMESPACE}
kubectl scale deployment/payment-service-blue --replicas=0 -n ${NAMESPACE}
kubectl scale deployment/tenant-service-blue --replicas=0 -n ${NAMESPACE}

# 4. Run smoke tests
echo "Running smoke tests..."
./scripts/smoke-tests.sh green

echo "=== Rollback completed successfully ==="
```

### 3. Database Migration Rollback

```bash
#!/bin/bash
# rollback-migrations.sh

set -euo pipefail

echo "=== Rolling Back Database Migrations ==="

# 1. Check if rollback is safe
echo "Checking migration safety..."
alembic current

read -p "WARNING: This will rollback migrations. Are you sure? (yes/no): " confirm
if [ "$confirm" != "yes" ]; then
  echo "Rollback cancelled"
  exit 1
fi

# 2. Execute rollback
echo "Rolling back one revision..."
alembic downgrade -1

# 3. Verify
echo "Verifying rollback..."
alembic current

echo "=== Migration rollback completed ==="
```

### 4. Landing Website Rollback

```bash
#!/bin/bash
# rollback-landing.sh

set -euo pipefail

PREVIOUS_VERSION="${PREVIOUS_VERSION}"

echo "=== Rolling Back Landing Website ==="

# 1. Restore previous version from S3
echo "Restoring previous version..."
aws s3 sync s3://mcccp-landing-site/${PREVIOUS_VERSION}/ s3://mcccp-landing-site/ \
  --delete

# 2. Invalidate CDN
echo "Invalidating CDN cache..."
aws cloudfront create-invalidation \
  --distribution-id ${CLOUDFRONT_DISTRIBUTION_ID} \
  --paths "/*"

# 3. Verify
echo "Verifying rollback..."
curl -sf https://mcccp.io/ | grep -q "${PREVIOUS_VERSION}" || exit 1

echo "=== Landing website rollback completed ==="
```

### 5. Mobile App Rollback

```bash
#!/bin/bash
# rollback-mobile.sh

set -euo pipefail

echo "=== Rolling Back Mobile App ==="

# 1. Halt current rollout
echo "Halting current rollout..."
fastlane halt_rollout

# 2. Promote previous version
echo "Promoting previous version..."
fastlane promote_previous_version

# 3. Notify users (if critical issue)
echo "Sending rollback notification..."
./scripts/notify-users.sh "critical" "We have rolled back to a stable version"

echo "=== Mobile app rollback completed ==="
```

---

## Communication Plan

### Pre-Deployment Communication

| Timing | Audience | Channel | Message |
|--------|----------|---------|---------|
| 24 hours before | Engineering | Slack #deployments | Deployment scheduled |
| 4 hours before | Stakeholders | Email | Maintenance window notice |
| 30 minutes before | On-call team | Slack DM | Standby notice |

### During Deployment

| Event | Audience | Channel | Message |
|-------|----------|---------|---------|
| Deployment started | Engineering | Slack #deployments | :rocket: Starting deployment vX.Y.Z |
| Database migration | Engineering | Slack #deployments | :floppy_disk: Running migrations |
| Traffic switch | Engineering | Slack #deployments | :traffic_light: Switching traffic |
| Health check fail | Engineering | PagerDuty | :rotating_light: Deployment issues |
| Rollback initiated | Engineering + Stakeholders | Slack #deployments + Email | :warning: Rolling back |

### Post-Deployment Communication

| Event | Audience | Channel | Message |
|-------|----------|---------|---------|
| Deployment success | Engineering | Slack #deployments | :white_check_mark: Deployment complete |
| Deployment success | Stakeholders | Email | Release notes + maintenance complete |
| 1 hour after | Engineering | Slack #deployments | Metrics report |
| 24 hours after | Engineering | Slack #deployments | Post-deployment review reminder |

### Communication Templates

**Deployment Start:**
```
:rocket: **Deployment Started**
Version: vX.Y.Z
Environment: Production
Window: HH:MM - HH:MM UTC
Changes: [Link to CHANGELOG]
Rollback Plan: [Link to runbook]
```

**Deployment Success:**
```
:white_check_mark: **Deployment Complete**
Version: vX.Y.Z successfully deployed
Health Checks: PASS
Error Rate: 0.05% (normal)
Response Time: 120ms p95
All systems operational
```

**Rollback Notice:**
```
:warning: **Rollback Initiated**
Version: vX.Y.Z
Reason: [Error rate spike / Performance degradation / Manual trigger]
Rolling back to: vX.Y.Z-1
ETA: 5 minutes
```

---

## Emergency Procedures

### 1. Critical Service Outage

```bash
#!/bin/bash
# emergency-failover.sh

set -euo pipefail

echo "=== EMERGENCY FAILOVER ==="

# 1. Immediate traffic switch to DR
echo "Switching to disaster recovery..."
kubectl patch service api-gateway -n production -p \
  '{"spec":{"selector":{"region":"dr"}}}'

# 2. Scale up DR environment
echo "Scaling up DR..."
kubectl scale deployment --all --replicas=5 -n production-dr

# 3. Notify on-call
echo "Triggering PagerDuty..."
curl -X POST https://events.pagerduty.com/v2/enqueue \
  -H "Content-Type: application/json" \
  -d '{
    "routing_key": "'${PAGERDUTY_KEY}'",
    "event_action": "trigger",
    "payload": {
      "summary": "EMERGENCY: Production failover activated",
      "severity": "critical",
      "source": "deployment-runbook"
    }
  }'

echo "=== Emergency failover completed ==="
```

### 2. Database Corruption

```bash
#!/bin/bash
# emergency-db-restore.sh

set -euo pipefail

echo "=== EMERGENCY DATABASE RESTORE ==="

# 1. Stop all writes
echo "Stopping write operations..."
kubectl scale deployment api-services --replicas=0 -n production

# 2. Identify last good backup
echo "Finding last good backup..."
BACKUP_FILE=$(aws s3 ls s3://mcccp-backups/postgresql/ | sort | tail -1 | awk '{print $4}')

# 3. Restore from backup
echo "Restoring from backup: ${BACKUP_FILE}..."
aws s3 cp s3://mcccp-backups/postgresql/${BACKUP_FILE} /tmp/
pg_restore -d ${DATABASE_URL} /tmp/${BACKUP_FILE}

# 4. Verify and restart
echo "Verifying restore..."
psql ${DATABASE_URL} -c "SELECT COUNT(*) FROM users;"

echo "Starting services..."
kubectl scale deployment api-services --replicas=3 -n production

echo "=== Database restore completed ==="
```

### 3. Security Incident

```bash
#!/bin/bash
# emergency-security.sh

set -euo pipefail

echo "=== SECURITY INCIDENT RESPONSE ==="

# 1. Isolate affected services
echo "Isolating services..."
kubectl network policy apply -f infrastructure/security/isolation-policy.yaml

# 2. Rotate credentials
echo "Rotating credentials..."
./scripts/rotate-credentials.sh

# 3. Enable enhanced logging
echo "Enabling audit mode..."
kubectl apply -f infrastructure/security/audit-mode.yaml

# 4. Notify security team
echo "Notifying security team..."
curl -X POST ${SECURITY_WEBHOOK} \
  -H "Content-Type: application/json" \
  -d '{"severity": "critical", "type": "security_incident"}'

echo "=== Security response completed ==="
```

---

## Appendix

### A. Quick Reference Commands

```bash
# Check deployment status
kubectl get deployments -n production
kubectl get pods -n production

# View logs
kubectl logs -f deployment/auth-service -n production

# Port forward for debugging
kubectl port-forward svc/api-gateway 8080:80 -n production

# Database access
kubectl exec -it postgresql-0 -n production -- psql -U mcccp

# Redis access
kubectl exec -it redis-0 -n production -- redis-cli
```

### B. Deployment History

| Date | Version | Deployed By | Status | Notes |
|------|---------|-------------|--------|-------|
| 2026-02-14 | 1.0.0 | Platform Team | Success | Initial release |

### C. Contact Information

| Role | Name | Slack | Phone |
|------|------|-------|-------|
| Platform Lead | TBD | @platform-lead | +XXX-XXX-XXXX |
| On-Call Engineer | Rotating | @on-call | PagerDuty |
| Database Admin | TBD | @dba | +XXX-XXX-XXXX |
| Security Lead | TBD | @security | +XXX-XXX-XXXX |

---

*End of Document*
