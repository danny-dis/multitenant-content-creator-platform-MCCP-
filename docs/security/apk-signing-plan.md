# APK Signing and Key Management Plan

## Overview

This document outlines the comprehensive signing and key management strategy for the multi-tenant Android creator platform. This plan ensures secure APK distribution while supporting both sideloaded distribution (initial) and future Google Play Store listings.

**Version:** 1.0  
**Last Updated:** 2026-02-14  
**Classification:** Internal - Confidential  

---

## Table of Contents

1. [Key Architecture](#key-architecture)
2. [Key Generation Procedures](#key-generation-procedures)
3. [Keystore Management](#keystore-management)
4. [Environment-Specific Configurations](#environment-specific-configurations)
5. [Google Play App Signing Migration](#google-play-app-signing-migration)
6. [Key Rotation Strategy](#key-rotation-strategy)
7. [Backup and Recovery](#backup-and-recovery)
8. [Access Control](#access-control)
9. [Command Reference](#command-reference)
10. [Compliance and Audit](#compliance-and-audit)

---

## Key Architecture

### Key Hierarchy

```
┌─────────────────────────────────────────────────────────────┐
│                    KEY ARCHITECTURE                         │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │           MASTER KEY (HSM Protected)                │   │
│  │    - Root of Trust                                  │   │
│  │    - Never leaves HSM                               │   │
│  │    - Used for signing intermediate certs            │   │
│  └──────────────────┬──────────────────────────────────┘   │
│                     │                                        │
│          ┌──────────┼──────────┬──────────┐                 │
│          │          │          │          │                 │
│          ▼          ▼          ▼          ▼                 │
│     ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐        │
│     │  DEV    │ │ STAGING │ │   PROD  │ │  PLAY   │        │
│     │  KEYS   │ │  KEYS   │ │  KEYS   │ │  STORE  │        │
│     └─────────┘ └─────────┘ └─────────┘ └─────────┘        │
│                                                             │
│  Environment Separation:                                    │
│  - Debug: Developer-local keys (expiring)                   │
│  - Staging: Shared team keys (6-month rotation)             │
│  - Production: Dedicated keys (12-month rotation)           │
│  - Play Store: Google-managed keys                          │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### Key Specifications

| Parameter | Debug | Staging | Production | Play Store Upload |
|-----------|-------|---------|------------|-------------------|
| Algorithm | RSA | RSA | RSA | RSA |
| Key Size | 2048-bit | 3072-bit | 3072-bit | 4096-bit |
| Validity | 365 days | 730 days | 1095 days | 9125 days (25 years) |
| Digest | SHA-256 | SHA-256 | SHA-256 | SHA-256 |
| Storage | Local | Encrypted Vault | HSM + Vault | Google HSM |
| Rotation | On expiry | 6 months | 12 months | On request |

---

## Key Generation Procedures

### Prerequisites

```bash
# Verify Java version (Java 11 or higher required)
java -version

# Ensure keytool is available
which keytool

# Install additional tools if needed
# Ubuntu/Debian:
sudo apt-get install openssl openssh-client

# macOS:
brew install openssl

# Windows (with Chocolatey):
choco install openssl
```

### Password Generation Standards

All keystore passwords MUST meet the following criteria:

- **Minimum length:** 24 characters
- **Character classes:** At least 3 of 4 (uppercase, lowercase, digits, special)
- **Entropy:** Minimum 80 bits
- **Generation:** Cryptographically secure random

```bash
# Generate compliant password using OpenSSL
openssl rand -base64 32

# Alternative using /dev/urandom
tr -dc 'A-Za-z0-9!@#$%^&*' < /dev/urandom | head -c 32; echo

# For Windows PowerShell
-join ((48..57) + (65..90) + (97..122) + (33,35,36,37,38,64) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
```

### Production Key Generation

**⚠️ CRITICAL: Production keys must be generated in a secure environment with no network access.**

```bash
#!/bin/bash
# generate-production-key.sh

set -euo pipefail

APP_NAME="${1:-myapp}"
ENVIRONMENT="production"
KEY_ALIAS="${APP_NAME}-${ENVIRONMENT}"
KEYSTORE_FILE="${APP_NAME}-${ENVIRONMENT}.keystore"
VALIDITY_DAYS=1095
KEY_SIZE=3072

# Generate cryptographically secure passwords
KEYSTORE_PASSWORD=$(openssl rand -base64 32)
KEY_PASSWORD=$(openssl rand -base64 32)

# Create keystore directory
mkdir -p ./keystores/${ENVIRONMENT}

# Generate the keystore
keytool -genkeypair \
    -alias "${KEY_ALIAS}" \
    -keyalg RSA \
    -keysize ${KEY_SIZE} \
    -validity ${VALIDITY_DAYS} \
    -keystore "./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}" \
    -storepass "${KEYSTORE_PASSWORD}" \
    -keypass "${KEY_PASSWORD}" \
    -dname "CN=Multi-Tenant Platform, OU=Security, O=Company, L=City, ST=State, C=US" \
    -storetype PKCS12 \
    -v

# Export certificate for reference
keytool -exportcert \
    -alias "${KEY_ALIAS}" \
    -keystore "./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}" \
    -storepass "${KEYSTORE_PASSWORD}" \
    -file "./keystores/${ENVIRONMENT}/${KEY_ALIAS}.cer" \
    -rfc

# Display certificate details
keytool -list \
    -v \
    -keystore "./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}" \
    -storepass "${KEYSTORE_PASSWORD}"

echo "=========================================="
echo "KEYSTORE GENERATED SUCCESSFULLY"
echo "=========================================="
echo "Keystore: ./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}"
echo "Alias: ${KEY_ALIAS}"
echo "Certificate: ./keystores/${ENVIRONMENT}/${KEY_ALIAS}.cer"
echo ""
echo "⚠️  STORE PASSWORDS SECURELY - THEY ARE NOT SAVED"
echo "=========================================="
echo "Keystore Password: ${KEYSTORE_PASSWORD}"
echo "Key Password: ${KEY_PASSWORD}"
echo "=========================================="

# Clear password variables from memory
unset KEYSTORE_PASSWORD KEY_PASSWORD
```

### Staging Key Generation

```bash
#!/bin/bash
# generate-staging-key.sh

set -euo pipefail

APP_NAME="${1:-myapp}"
ENVIRONMENT="staging"
KEY_ALIAS="${APP_NAME}-${ENVIRONMENT}"
KEYSTORE_FILE="${APP_NAME}-${ENVIRONMENT}.keystore"
VALIDITY_DAYS=730
KEY_SIZE=3072

# Load passwords from environment or generate
KEYSTORE_PASSWORD="${STAGING_KEYSTORE_PASSWORD:-$(openssl rand -base64 32)}"
KEY_PASSWORD="${STAGING_KEY_PASSWORD:-$(openssl rand -base64 32)}"

mkdir -p ./keystores/${ENVIRONMENT}

keytool -genkeypair \
    -alias "${KEY_ALIAS}" \
    -keyalg RSA \
    -keysize ${KEY_SIZE} \
    -validity ${VALIDITY_DAYS} \
    -keystore "./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}" \
    -storepass "${KEYSTORE_PASSWORD}" \
    -keypass "${KEY_PASSWORD}" \
    -dname "CN=Multi-Tenant Platform Staging, OU=Security, O=Company, L=City, ST=State, C=US" \
    -storetype PKCS12

echo "Staging keystore generated: ./keystores/${ENVIRONMENT}/${KEYSTORE_FILE}"
```

### Debug Key Generation

Debug keys are auto-generated by Android Studio but can be customized:

```bash
# Standard Android debug keystore
keytool -genkeypair \
    -alias androiddebugkey \
    -keyalg RSA \
    -keysize 2048 \
    -validity 365 \
    -keystore ~/.android/debug.keystore \
    -storepass android \
    -keypass android \
    -dname "CN=Android Debug,O=Android,C=US"
```

**Note:** For team development, distribute a shared debug keystore to ensure consistent signing:

```bash
# Create shared debug keystore
cp ~/.android/debug.keystore ./shared-debug.keystore

# Distribute securely to team members
# Never commit to version control!
```

---

## Keystore Management

### Storage Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                     KEYSTORE STORAGE                           │
├────────────────────────────────────────────────────────────────┤
│                                                                │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐     │
│  │   Local Dev  │    │    CI/CD     │    │  Production  │     │
│  └──────┬───────┘    └──────┬───────┘    └──────┬───────┘     │
│         │                   │                   │              │
│         ▼                   ▼                   ▼              │
│  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐     │
│  │ ~/.android/  │    │ GitHub/Vault │    │ Cloud HSM    │     │
│  │   debug.keyst│    │   Secrets    │    │  (AWS/Azure) │     │
│  └──────────────┘    └──────────────┘    └──────────────┘     │
│                                                                │
│  Access Methods:                                               │
│  - Local: Developer machine, never committed                   │
│  - CI/CD: Injected at build time, encrypted at rest            │
│  - Prod: HSM with strict access controls                       │
│                                                                │
└────────────────────────────────────────────────────────────────┘
```

### Keystore Naming Convention

```
{app-name}-{environment}-{tenant-id?}-{date}.keystore

Examples:
- creator-platform-production-20260214.keystore
- creator-platform-staging-tenant1-20260214.keystore
- creator-platform-debug.keystore
```

### Keystore File Organization

```
keystores/
├── production/
│   ├── creator-platform-production-20260214.keystore
│   ├── creator-platform-production-20260214.cer
│   └── README.md
├── staging/
│   ├── creator-platform-staging-20260214.keystore
│   ├── creator-platform-staging-20260214.cer
│   └── README.md
├── debug/
│   ├── shared-debug.keystore
│   └── README.md
└── play-store/
    ├── upload-keystore.jks
    ├── upload-certificate.pem
    └── README.md
```

### Keystore Metadata

Each keystore must include a metadata file:

```yaml
# keystores/production/creator-platform-production-20260214.meta.yaml
keystore:
  filename: creator-platform-production-20260214.keystore
  alias: creator-platform-production
  created: 2026-02-14T10:30:00Z
  created_by: security-team@company.com
  environment: production
  algorithm: RSA
  key_size: 3072
  validity_days: 1095
  expires: 2029-02-14T10:30:00Z
  hash_algorithm: SHA-256
  
certificate:
  fingerprint_md5: XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX
  fingerprint_sha1: XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX
  fingerprint_sha256: XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX:XX
  
storage:
  location: AWS KMS / Azure Key Vault
  backup_location: Offline vault
  last_backup: 2026-02-14T12:00:00Z
  
rotation:
  scheduled_date: 2027-02-14
  notification_lead_days: 90
  
access:
  authorized_personnel:
    - security-lead@company.com
    - devops-lead@company.com
  last_accessed: 2026-02-14T10:35:00Z
  access_count: 1
```

---

## Environment-Specific Configurations

### Debug Configuration

```gradle
// app/build.gradle
android {
    signingConfigs {
        debug {
            storeFile file(System.getenv('DEBUG_KEYSTORE') ?: "${System.getProperty('user.home')}/.android/debug.keystore")
            storePassword 'android'
            keyAlias 'androiddebugkey'
            keyPassword 'android'
        }
    }
    
    buildTypes {
        debug {
            signingConfig signingConfigs.debug
            debuggable true
            minifyEnabled false
        }
    }
}
```

### Staging Configuration

```gradle
// app/build.gradle
android {
    signingConfigs {
        staging {
            storeFile file(System.getenv('STAGING_KEYSTORE_FILE') ?: "keystores/staging/creator-platform-staging.keystore")
            storePassword System.getenv('STAGING_KEYSTORE_PASSWORD')
            keyAlias System.getenv('STAGING_KEY_ALIAS') ?: 'creator-platform-staging'
            keyPassword System.getenv('STAGING_KEY_PASSWORD')
        }
    }
    
    buildTypes {
        staging {
            signingConfig signingConfigs.staging
            debuggable false
            minifyEnabled true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
            applicationIdSuffix '.staging'
            versionNameSuffix '-staging'
        }
    }
}
```

### Production Configuration

```gradle
// app/build.gradle
android {
    signingConfigs {
        production {
            // Never hardcode passwords - always from environment
            storeFile file(System.getenv('PRODUCTION_KEYSTORE_FILE') ?: "keystores/production/creator-platform-production.keystore")
            storePassword System.getenv('PRODUCTION_KEYSTORE_PASSWORD')
            keyAlias System.getenv('PRODUCTION_KEY_ALIAS') ?: 'creator-platform-production'
            keyPassword System.getenv('PRODUCTION_KEY_PASSWORD')
            
            // Enable v1 and v2 signing for maximum compatibility
            enableV1Signing true
            enableV2Signing true
        }
    }
    
    buildTypes {
        release {
            signingConfig signingConfigs.production
            debuggable false
            minifyEnabled true
            shrinkResources true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
        }
    }
}
```

### Environment Variable Template

```bash
# .env.template - DO NOT COMMIT ACTUAL VALUES
# Copy to .env.local and fill in values

# Debug (optional - defaults to standard Android debug keystore)
DEBUG_KEYSTORE_FILE=/path/to/debug.keystore
DEBUG_KEYSTORE_PASSWORD=android
DEBUG_KEY_ALIAS=androiddebugkey
DEBUG_KEY_PASSWORD=android

# Staging
STAGING_KEYSTORE_FILE=/secure/path/to/staging.keystore
STAGING_KEYSTORE_PASSWORD=<GENERATED_PASSWORD>
STAGING_KEY_ALIAS=creator-platform-staging
STAGING_KEY_PASSWORD=<GENERATED_PASSWORD>

# Production
PRODUCTION_KEYSTORE_FILE=/secure/path/to/production.keystore
PRODUCTION_KEYSTORE_PASSWORD=<GENERATED_PASSWORD>
PRODUCTION_KEY_ALIAS=creator-platform-production
PRODUCTION_KEY_PASSWORD=<GENERATED_PASSWORD>

# Play Store Upload (when ready)
PLAY_UPLOAD_KEYSTORE_FILE=/secure/path/to/upload.keystore
PLAY_UPLOAD_KEYSTORE_PASSWORD=<GENERATED_PASSWORD>
PLAY_UPLOAD_KEY_ALIAS=upload
PLAY_UPLOAD_KEY_PASSWORD=<GENERATED_PASSWORD>
```

---

## Google Play App Signing Migration

### Overview

Google Play App Signing is mandatory for new apps and provides:
- Google-managed signing key (stored in HSM)
- Upload key for verification
- Key loss protection
- Opt-in to key upgrades

### Migration Timeline

```
Phase 1 (Current): Sideloaded Distribution
├─ Use production keystore directly
├─ Distribute APKs via secure channels
└─ Maintain full control over signing keys

Phase 2 (Month 6): Prepare for Play Store
├─ Generate upload keystore
├─ Create Play Console account
├─ Set up Google Play App Signing
└─ Test internal sharing

Phase 3 (Month 12): Play Store Launch
├─ Enroll in Play App Signing
├─ Opt-in for Google-managed signing key
├─ Distribute via Play Store
└─ Continue sideloaded for enterprise
```

### Upload Keystore Generation

```bash
#!/bin/bash
# generate-upload-keystore.sh - For Google Play

set -euo pipefail

APP_NAME="${1:-creator-platform}"
UPLOAD_KEYSTORE="${APP_NAME}-upload.keystore"
VALIDITY_DAYS=9125  # 25 years (Google recommendation)
KEY_SIZE=4096

# Generate strong passwords
KEYSTORE_PASSWORD=$(openssl rand -base64 32)
KEY_PASSWORD=$(openssl rand -base64 32)

mkdir -p ./keystores/play-store

# Generate upload keystore
keytool -genkeypair \
    -alias "upload" \
    -keyalg RSA \
    -keysize ${KEY_SIZE} \
    -validity ${VALIDITY_DAYS} \
    -keystore "./keystores/play-store/${UPLOAD_KEYSTORE}" \
    -storepass "${KEYSTORE_PASSWORD}" \
    -keypass "${KEY_PASSWORD}" \
    -dname "CN=Multi-Tenant Platform, OU=Mobile Team, O=Company, L=City, ST=State, C=US" \
    -storetype PKCS12

# Export upload certificate
keytool -exportcert \
    -alias "upload" \
    -keystore "./keystores/play-store/${UPLOAD_KEYSTORE}" \
    -storepass "${KEYSTORE_PASSWORD}" \
    -file "./keystores/play-store/upload-certificate.pem" \
    -rfc

echo "========================================"
echo "UPLOAD KEYSTORE GENERATED"
echo "========================================"
echo "Keystore: ./keystores/play-store/${UPLOAD_KEYSTORE}"
echo "Certificate: ./keystores/play-store/upload-certificate.pem"
echo ""
echo "⚠️  Upload certificate fingerprint for Play Console:"
keytool -list \
    -v \
    -keystore "./keystores/play-store/${UPLOAD_KEYSTORE}" \
    -alias "upload" \
    -storepass "${KEYSTORE_PASSWORD}" | grep "Certificate fingerprints"

echo ""
echo "🔒 STORE THESE SECURELY:"
echo "Keystore Password: ${KEYSTORE_PASSWORD}"
echo "Key Password: ${KEY_PASSWORD}"
echo "========================================"

unset KEYSTORE_PASSWORD KEY_PASSWORD
```

### Google Play Console Setup

1. **Create Play Console Account**
   - Register at https://play.google.com/console
   - Pay one-time $25 registration fee
   - Complete account verification

2. **Create App**
   - Click "Create app"
   - Set default language
   - Choose app type (App or Game)
   - Provide free or paid designation

3. **Enable Google Play App Signing**
   ```
   Setup → App Signing → App Signing Key
   
   Choose one:
   ├─ Let Google create and manage app signing key (Recommended)
   │  └─ Google generates and protects key in HSM
   │
   └─ Use existing app signing key (Advanced)
      └─ Export from existing keystore
   ```

4. **Register Upload Key**
   ```
   Setup → App Signing → Upload Key
   
   Options:
   ├─ Generate upload key locally (shown above)
   ├─ Export certificate fingerprint
   └─ Register in Play Console
   ```

5. **Certificate Fingerprint Registration**
   ```bash
   # Get fingerprint for Play Console
   keytool -list -v \
       -keystore upload.keystore \
       -alias upload \
       -storepass YOUR_PASSWORD
   
   # Copy SHA-256 fingerprint to Play Console
   ```

### Google Play Signing Configuration

```gradle
// app/build.gradle
android {
    signingConfigs {
        playUpload {
            storeFile file(System.getenv('PLAY_UPLOAD_KEYSTORE'))
            storePassword System.getenv('PLAY_UPLOAD_KEYSTORE_PASSWORD')
            keyAlias System.getenv('PLAY_UPLOAD_KEY_ALIAS') ?: 'upload'
            keyPassword System.getenv('PLAY_UPLOAD_KEY_PASSWORD')
            
            enableV1Signing true
            enableV2Signing true
            enableV3Signing true  # Required for Play Store
        }
    }
    
    buildTypes {
        playStore {
            signingConfig signingConfigs.playUpload
            debuggable false
            minifyEnabled true
            shrinkResources true
        }
    }
}
```

### Key Export for Google Play (If Migrating Existing Key)

```bash
# Only if you have existing app and want to migrate signing to Google
# This is IRREVERSIBLE - proceed with caution

# 1. Export private key from existing keystore
keytool -importkeystore \
    -srckeystore existing-production.keystore \
    -destkeystore app-signing-private-key.pem \
    -srcalias production-alias \
    -srcstorepass EXISTING_STORE_PASS \
    -srckeypass EXISTING_KEY_PASS \
    -deststoretype PKCS12 \
    -deststorepass TEMP_PASS

# 2. Convert to required format
openssl pkcs12 -in app-signing-private-key.pem \
    -nodes -out private-key.pem \
    -passin pass:TEMP_PASS

# 3. Use Play Console's PEPK tool for encryption
java -jar pepk.jar \
    --keystore=existing-production.keystore \
    --alias=production-alias \
    --output=encrypted-private-key.zip \
    --signing-keystore=upload.keystore \
    --signing-key-alias=upload \
    --encryptionkey=PLAY_CONSOLE_ENCRYPTION_KEY

# 4. Upload encrypted-private-key.zip to Play Console
```

---

## Key Rotation Strategy

### Rotation Triggers

| Trigger | Action Required | Timeline |
|---------|----------------|----------|
| Scheduled rotation | Proactive key update | 90 days before expiry |
| Compromise suspected | Emergency rotation | Immediate |
| Personnel change | Access review | Within 30 days |
| Policy violation | Audit and rotation | Within 7 days |
| Algorithm deprecation | Upgrade to newer algo | Per security advisory |

### Scheduled Rotation Process

```
┌─────────────────────────────────────────────────────────────┐
│              SCHEDULED KEY ROTATION FLOW                    │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  Day -90: Notification                                      │
│  ├─ Automated alert sent to security team                   │
│  └─ Create rotation ticket in tracking system               │
│                                                             │
│  Day -60: Preparation                                       │
│  ├─ Generate new key pair                                   │
│  ├─ Test signing with new key                               │
│  └─ Update CI/CD pipelines                                  │
│                                                             │
│  Day -30: Staged Rollout                                    │
│  ├─ Deploy to staging environment                           │
│  ├─ Verify app updates work correctly                       │
│  └─ Monitor for signing-related issues                      │
│                                                             │
│  Day 0: Activation                                          │
│  ├─ Switch production builds to new key                     │
│  ├─ Archive old key (keep for verification)                 │
│  └─ Update key metadata                                     │
│                                                             │
│  Day +30: Cleanup                                           │
│  ├─ Revoke old key access                                   │
│  ├─ Remove old key from active systems                      │
│  └─ Document rotation completion                            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### Emergency Rotation Procedure

```bash
#!/bin/bash
# emergency-key-rotation.sh

set -euo pipefail

INCIDENT_ID="${1}"
ENVIRONMENT="${2:-production}"
APP_NAME="${3:-creator-platform}"

echo "🚨 EMERGENCY KEY ROTATION INITIATED"
echo "Incident ID: ${INCIDENT_ID}"
echo "Environment: ${ENVIRONMENT}"
echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo ""

# 1. Immediate response
echo "Step 1: Securing current keys..."
# Revoke CI/CD access to old keys
# This depends on your secrets management system
case $SECRETS_BACKEND in
    "aws-secrets-manager")
        aws secretsmanager delete-secret \
            --secret-id "android-signing/${ENVIRONMENT}" \
            --force-delete-without-recovery || true
        ;;
    "vault")
        vault kv delete secret/android-signing/${ENVIRONMENT} || true
        ;;
esac

# 2. Generate new keys
echo "Step 2: Generating new signing keys..."
./infrastructure/security/generate-keys.sh ${APP_NAME} ${ENVIRONMENT}

# 3. Update secrets store
echo "Step 3: Updating secrets management..."
# Upload new keys to secure storage

# 4. Invalidate old builds
echo "Step 4: Invalidating old builds..."
# Mark old APKs as revoked in distribution system

# 5. Notify stakeholders
echo "Step 5: Sending notifications..."
cat <<EOF | mail -s "URGENT: Signing Key Rotated - ${INCIDENT_ID}" security-team@company.com
Signing keys for ${APP_NAME} ${ENVIRONMENT} have been rotated due to incident ${INCIDENT_ID}.

Actions taken:
- Old keys revoked
- New keys generated and deployed
- Old APKs marked as revoked

New certificate fingerprint: $(keytool -list -keystore new.keystore -storepass $(cat new.pass) | grep SHA256)

Please update your trust anchors if applicable.
EOF

echo ""
echo "✅ Emergency rotation completed"
echo "Incident documentation required within 24 hours"
```

### Multi-Tenant Key Rotation

For platforms with multiple tenants, support tenant-specific rotations:

```bash
#!/bin/bash
# rotate-tenant-key.sh

TENANT_ID="${1}"
NEW_KEY_ALIAS="tenant-${TENANT_ID}-$(date +%Y%m%d)"

# Generate tenant-specific key
keytool -genkeypair \
    -alias "${NEW_KEY_ALIAS}" \
    -keyalg RSA \
    -keysize 3072 \
    -validity 365 \
    -keystore "tenant-${TENANT_ID}.keystore" \
    -storepass "$(cat /secure/tenant-${TENANT_ID}-keystore.pass)" \
    -dname "CN=Tenant ${TENANT_ID}, OU=Platform, O=Company, C=US"

# Update tenant record
curl -X POST https://api.company.com/tenants/${TENANT_ID}/signing-key \
    -H "Authorization: Bearer ${ADMIN_TOKEN}" \
    -d "{
        \"key_alias\": \"${NEW_KEY_ALIAS}\",
        \"effective_date\": \"$(date -u +"%Y-%m-%dT%H:%M:%SZ")\",
        \"certificate_fingerprint\": \"$(keytool -list -v -keystore tenant-${TENANT_ID}.keystore -alias ${NEW_KEY_ALIAS} | grep SHA256 | awk '{print $2}')\"
    }"
```

---

## Backup and Recovery

### Backup Strategy

```
┌────────────────────────────────────────────────────────────────┐
│                    BACKUP ARCHITECTURE                         │
├────────────────────────────────────────────────────────────────┤
│                                                                │
│   Primary (Active)        Secondary (Hot)      Tertiary (Cold)│
│   ┌──────────────┐        ┌──────────────┐     ┌──────────┐   │
│   │ Cloud HSM    │◄──────►│ Vault HA     │     │ Offline  │   │
│   │ (AWS/Azure)  │        │ (Replicated) │────►│ Storage  │   │
│   └──────────────┘        └──────────────┘     └──────────┘   │
│         │                       │                    │         │
│         │                       │                    │         │
│         ▼                       ▼                    ▼         │
│   ┌──────────────┐        ┌──────────────┐     ┌──────────┐   │
│   │ Real-time    │        │ Hourly       │     │ Monthly  │   │
│   │ replication  │        │ snapshots    │     │ archives │   │
│   └──────────────┘        └──────────────┘     └──────────┘   │
│                                                                │
└────────────────────────────────────────────────────────────────┘
```

### Backup Procedures

```bash
#!/bin/bash
# backup-keys.sh

set -euo pipefail

BACKUP_DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="/secure/backups/keys/${BACKUP_DATE}"
RETENTION_DAYS=2555  # 7 years

mkdir -p "${BACKUP_DIR}"

# Backup production keys
if [ -d "keystores/production" ]; then
    tar -czf "${BACKUP_DIR}/production-keys.tar.gz" keystores/production/
    echo "Production keys backed up"
fi

# Backup staging keys
if [ -d "keystores/staging" ]; then
    tar -czf "${BACKUP_DIR}/staging-keys.tar.gz" keystores/staging/
    echo "Staging keys backed up"
fi

# Create metadata
 cat > "${BACKUP_DIR}/backup-metadata.json" <<EOF
{
    "backup_date": "${BACKUP_DATE}",
    "backup_type": "scheduled",
    "backed_up_by": "$(whoami)",
    "hostname": "$(hostname)",
    "retention_until": "$(date -d "+${RETENTION_DAYS} days" +%Y-%m-%d)",
    "checksums": {
        "production": "$(sha256sum ${BACKUP_DIR}/production-keys.tar.gz | cut -d' ' -f1)",
        "staging": "$(sha256sum ${BACKUP_DIR}/staging-keys.tar.gz | cut -d' ' -f1)"
    }
}
EOF

# Encrypt backup
gpg --symmetric --cipher-algo AES256 --compress-algo 1 \
    --output "${BACKUP_DIR}.gpg" \
    -c "${BACKUP_DIR}"

# Upload to secure storage
aws s3 cp "${BACKUP_DIR}.gpg" s3://company-security-backups/android-keys/

# Cleanup unencrypted
rm -rf "${BACKUP_DIR}"

# Cleanup old backups (older than retention period)
aws s3 ls s3://company-security-backups/android-keys/ | \
    awk '{print $4}' | \
    while read file; do
        file_date=$(echo $file | cut -d'_' -f1)
        if [ $(( ($(date +%s) - $(date -d "$file_date" +%s)) / 86400 )) -gt ${RETENTION_DAYS} ]; then
            aws s3 rm "s3://company-security-backups/android-keys/${file}"
        fi
    done

echo "Backup completed: ${BACKUP_DATE}"
```

### Offline Backup (Cold Storage)

For maximum security, maintain offline backups:

```bash
#!/bin/bash
# create-offline-backup.sh

BACKUP_DATE=$(date +%Y%m%d)
OFFLINE_DIR="/mnt/offline-drive/android-keys-${BACKUP_DATE}"

# Mount offline storage (air-gapped system)
mkdir -p "${OFFLINE_DIR}"

# Copy encrypted backups
cp keystores/production/*.keystore.gpg "${OFFLINE_DIR}/"
cp keystores/staging/*.keystore.gpg "${OFFLINE_DIR}/"

# Create recovery instructions
cat > "${OFFLINE_DIR}/RECOVERY.md" <<'EOF'
# Offline Key Recovery Instructions

## Emergency Access
1. Locate this drive in physical vault
2. Decrypt keystore files using recovery password
3. Import to new HSM instance

## Recovery Password Location
[REDACTED - See password manager entry "Signing Key Recovery"]

## Contact
Security Lead: security-lead@company.com
Alternate: ceo@company.com
EOF

# Verify backup integrity
sha256sum "${OFFLINE_DIR}"/* > "${OFFLINE_DIR}/checksums.txt"

# Generate paper backup (Shamir's Secret Sharing)
# Split recovery password into 3-of-5 shares
# Distribute to: CEO, CTO, Security Lead, Legal, Board Member

echo "Offline backup created: ${OFFLINE_DIR}"
echo "Store in physical safe with dual-control access"
```

### Recovery Procedures

#### Scenario 1: CI/CD Secrets Corruption

```bash
#!/bin/bash
# recover-from-vault.sh

ENVIRONMENT="${1:-production}"

# Retrieve from primary vault
vault kv get -format=json secret/android-signing/${ENVIRONMENT} | \
    jq -r '.data.data' > /tmp/recovered-keys.json

# Restore to CI/CD system
aws secretsmanager put-secret-value \
    --secret-id "android-signing/${ENVIRONMENT}" \
    --secret-string file:///tmp/recovered-keys.json

# Secure wipe
shred -u /tmp/recovered-keys.json

echo "Keys recovered from vault for ${ENVIRONMENT}"
```

#### Scenario 2: Complete Key Loss

```bash
#!/bin/bash
# disaster-recovery.sh

# This requires offline backup restoration
OFFLINE_BACKUP="/path/to/offline-backup"

# Decrypt offline backup
gpg --decrypt "${OFFLINE_BACKUP}/production-keys.tar.gz.gpg" > /tmp/keys.tar.gz

# Extract
tar -xzf /tmp/keys.tar.gz -C /tmp/

# Import to HSM
# (Implementation depends on HSM vendor)

# Verify
keytool -list -keystore /tmp/keystores/production/*.keystore

# Cleanup
shred -u /tmp/keys.tar.gz
rm -rf /tmp/keystores

echo "Disaster recovery completed"
```

---

## Access Control

### Role-Based Access Control (RBAC)

| Role | Generate Keys | View Keys | Use Keys | Rotate Keys | Delete Keys |
|------|--------------|-----------|----------|-------------|-------------|
| Security Lead | ✅ | ✅ | ❌ | ✅ | ✅ |
| DevOps Lead | ❌ | ✅ | ✅ | ✅ | ❌ |
| CI/CD Service | ❌ | ❌ | ✅ | ❌ | ❌ |
| Developer | ❌ | ❌ | ❌ | ❌ | ❌ |
| Auditor | ❌ | ✅ | ❌ | ❌ | ❌ |

### Access Control Implementation

#### AWS Implementation

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "SecurityTeamKeyAccess",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:role/SecurityLead"
      },
      "Action": [
        "kms:CreateKey",
        "kms:DescribeKey",
        "kms:EnableKey",
        "kms:DisableKey",
        "kms:ScheduleKeyDeletion",
        "kms:CancelKeyDeletion"
      ],
      "Resource": "*"
    },
    {
      "Sid": "DevOpsSigningAccess",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:role/DevOps"
      },
      "Action": [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
        "kms:DescribeKey"
      ],
      "Resource": "*",
      "Condition": {
        "StringEquals": {
          "kms:CallerAccount": "123456789012"
        }
      }
    },
    {
      "Sid": "CIDCPipelineAccess",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:role/CICDPipeline"
      },
      "Action": [
        "kms:Decrypt"
      ],
      "Resource": "*",
      "Condition": {
        "StringEquals": {
          "kms:ViaService": "secretsmanager.us-east-1.amazonaws.com"
        }
      }
    }
  ]
}
```

#### HashiCorp Vault Implementation

```hcl
# vault-policy-android-signing.hcl

# Security Lead - Full access
path "secret/data/android-signing/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "secret/metadata/android-signing/*" {
  capabilities = ["list", "read"]
}

# DevOps - Read and use keys
path "secret/data/android-signing/production" {
  capabilities = ["read"]
}

path "secret/data/android-signing/staging" {
  capabilities = ["read", "update"]
}

# CI/CD - Read-only for build signing
path "secret/data/android-signing/production" {
  capabilities = ["read"]
  allowed_parameters = {
    "keystore_password" = []
    "key_password" = []
  }
}

# Audit logging
path "sys/audit/*" {
  capabilities = ["read", "list"]
}
```

### Access Audit Trail

All key access must be logged:

```json
{
  "event_type": "KEY_ACCESS",
  "timestamp": "2026-02-14T10:30:00Z",
  "actor": {
    "type": "user",
    "id": "security-lead@company.com",
    "ip_address": "10.0.1.100"
  },
  "resource": {
    "type": "keystore",
    "environment": "production",
    "alias": "creator-platform-production"
  },
  "action": "view_certificate",
  "result": "success",
  "session_id": "sess_abc123",
  "mfa_verified": true
}
```

---

## Command Reference

### Key Generation Commands

```bash
# Generate 3072-bit RSA key for production
keytool -genkeypair \
    -alias production-key \
    -keyalg RSA \
    -keysize 3072 \
    -validity 1095 \
    -keystore production.keystore \
    -storetype PKCS12

# Generate 4096-bit RSA key for Play Store upload
keytool -genkeypair \
    -alias upload-key \
    -keyalg RSA \
    -keysize 4096 \
    -validity 9125 \
    -keystore upload.keystore \
    -storetype PKCS12

# Generate key with detailed certificate info
keytool -genkeypair \
    -alias detailed-key \
    -keyalg RSA \
    -keysize 3072 \
    -validity 730 \
    -keystore detailed.keystore \
    -storetype PKCS12 \
    -dname "CN=My Company, OU=Mobile Division, O=My Company Inc, L=San Francisco, ST=California, C=US" \
    -ext "san=dns:example.com,ip:192.168.1.1"
```

### APK Signing Commands

```bash
# Sign APK with v1 scheme (JAR signing)
apksigner sign \
    --ks production.keystore \
    --ks-key-alias production-key \
    --ks-pass pass:keystore_password \
    --key-pass pass:key_password \
    --v1-signing-enabled true \
    --v2-signing-enabled false \
    --out app-signed.apk \
    app-unsigned.apk

# Sign APK with v2+ schemes (recommended)
apksigner sign \
    --ks production.keystore \
    --ks-key-alias production-key \
    --ks-pass file:keystore.pass \
    --key-pass file:key.pass \
    --v1-signing-enabled true \
    --v2-signing-enabled true \
    --v3-signing-enabled true \
    --v4-signing-enabled false \
    --min-sdk-version 21 \
    --out app-signed.apk \
    app-unsigned.apk

# Sign with ZIP alignment verification
zipalign -v -p 4 app-unsigned.apk app-aligned.apk
apksigner sign --ks production.keystore --ks-key-alias production-key app-aligned.apk

# Sign multiple APKs in batch
for apk in *.apk; do
    apksigner sign \
        --ks production.keystore \
        --ks-key-alias production-key \
        --ks-pass pass:${KEYSTORE_PASS} \
        "${apk}"
done
```

### Key Verification Commands

```bash
# Verify APK signature
apksigner verify -v app-signed.apk

# Detailed APK signature verification
apksigner verify --verbose --print-certs app-signed.apk

# Check APK alignment
zipalign -c -v 4 app-signed.apk

# Verify with specific SDK version
apksigner verify --min-sdk-version 24 app-signed.apk
```

### Certificate Inspection Commands

```bash
# List keystore contents
keytool -list -v -keystore production.keystore

# List with store password
keytool -list -v -keystore production.keystore -storepass yourpassword

# Export certificate
keytool -exportcert \
    -alias production-key \
    -keystore production.keystore \
    -file production-cert.cer \
    -rfc

# View certificate details
keytool -printcert -file production-cert.cer

# View certificate from APK (extracted)
unzip -p app-signed.apk META-INF/*.RSA | keytool -printcert

# Get certificate fingerprints
keytool -list -v -keystore production.keystore | grep -A 2 "Certificate fingerprints"

# Generate MD5 fingerprint (legacy)
keytool -exportcert -alias production-key -keystore production.keystore | openssl dgst -md5

# Generate SHA1 fingerprint
keytool -exportcert -alias production-key -keystore production.keystore | openssl dgst -sha1

# Generate SHA256 fingerprint
keytool -exportcert -alias production-key -keystore production.keystore | openssl dgst -sha256

# Convert certificate to PEM format
keytool -exportcert -rfc -alias production-key -keystore production.keystore -file production-cert.pem
```

### Keystore Management Commands

```bash
# Change keystore password
keytool -storepasswd -keystore production.keystore

# Change key password
keytool -keypasswd -alias production-key -keystore production.keystore

# Delete a key from keystore
keytool -delete -alias old-key -keystore production.keystore

# Import certificate to keystore
keytool -importcert -alias imported-cert -file cert.cer -keystore production.keystore

# Export private key (requires openssl)
keytool -importkeystore \
    -srckeystore production.keystore \
    -destkeystore production.p12 \
    -deststoretype PKCS12

openssl pkcs12 -in production.p12 -nodes -nocerts -out production-private.key

# Convert JKS to PKCS12
keytool -importkeystore \
    -srckeystore old-format.jks \
    -destkeystore new-format.p12 \
    -srcstoretype JKS \
    -deststoretype PKCS12

# Check keystore integrity
keytool -list -keystore production.keystore
```

---

## Compliance and Audit

### Regulatory Compliance

| Regulation | Requirement | Implementation |
|------------|-------------|----------------|
| SOC 2 | Key access logging | CloudTrail + Vault audit logs |
| PCI-DSS | Encryption key management | HSM with dual-control |
| GDPR | Data protection | Encrypted backups, access controls |
| HIPAA | Audit trails | Immutable audit logs |

### Audit Checklist

**Monthly:**
- [ ] Review key access logs
- [ ] Verify backup integrity
- [ ] Check certificate expiry dates (90-day lookahead)
- [ ] Validate access controls

**Quarterly:**
- [ ] Key rotation readiness test
- [ ] Disaster recovery drill
- [ ] Access control review
- [ ] Compliance report generation

**Annually:**
- [ ] Full key rotation (scheduled)
- [ ] External security audit
- [ ] Policy review and update
- [ ] Team training

### Audit Log Retention

- **Access logs:** 7 years
- **Key changes:** 10 years
- **Backup metadata:** Life of backup + 2 years
- **Compliance reports:** 7 years

---

## Hardware Security Module (HSM) Recommendations

### HSM Options

| Provider | Service | Use Case | Cost Model |
|----------|---------|----------|------------|
| AWS | CloudHSM | Enterprise | $1.45/hour per HSM |
| Azure | Dedicated HSM | Enterprise | ~$4.42/hour |
| Google Cloud | Cloud HSM | Cloud-native | Per key version |
| Thales | Luna 7 | On-premise | Hardware cost |
| YubiKey | YubiHSM 2 | Small scale | ~$650 one-time |

### Implementation Example: AWS CloudHSM

```bash
# Initialize CloudHSM cluster
aws cloudhsmv2 create-cluster --hsm-type hsm1.medium --subnet-ids subnet-12345678 subnet-87654321

# Create HSM in cluster
aws cloudhsmv2 create-hsm --cluster-id cluster-abc123 --availability-zone us-east-1a

# Generate key in HSM
keytool -genkeypair \
    -alias hsm-production-key \
    -keyalg RSA \
    -keysize 3072 \
    -keystore NONE \
    -storetype CloudHSM

# Sign APK using HSM key
# Requires CloudHSM SDK integration with apksigner
```

### Security Benefits

1. **Key Protection:** Private keys never leave HSM
2. **Access Control:** Multi-factor authentication required
3. **Audit Logging:** All cryptographic operations logged
4. **Tamper Evidence:** Physical and logical tamper detection
5. **Compliance:** Meets FIPS 140-2 Level 3 requirements

---

## Appendices

### Appendix A: Key Comparison Matrix

| Aspect | Debug | Staging | Production | Play Upload |
|--------|-------|---------|------------|-------------|
| Key Size | 2048 | 3072 | 3072 | 4096 |
| Validity | 1 year | 2 years | 3 years | 25 years |
| Storage | Local | Encrypted vault | HSM | Encrypted vault |
| Access | All devs | DevOps team | Security only | Limited |
| Rotation | On expiry | 6 months | 12 months | On demand |
| Backup | Optional | Required | HSM + offline | Required |

### Appendix B: Quick Reference Card

```
┌────────────────────────────────────────────────────────────┐
│                    QUICK REFERENCE                         │
├────────────────────────────────────────────────────────────┤
│                                                            │
│ Generate Key:                                              │
│ keytool -genkeypair -alias KEY -keyalg RSA -keysize 3072   │
│   -validity 1095 -keystore FILE.keystore                   │
│                                                            │
│ Sign APK:                                                  │
│ apksigner sign --ks FILE.keystore --ks-key-alias KEY       │
│   --out signed.apk unsigned.apk                            │
│                                                            │
│ Verify APK:                                                │
│ apksigner verify -v signed.apk                             │
│                                                            │
│ Get Fingerprint:                                           │
│ keytool -list -v -keystore FILE.keystore | grep SHA256     │
│                                                            │
│ Emergency Contacts:                                        │
│ Security: security@company.com                             │
│ On-call: +1-555-SEC-HELP                                   │
│                                                            │
└────────────────────────────────────────────────────────────┘
```

### Appendix C: Troubleshooting Guide

| Issue | Solution |
|-------|----------|
| "Keystore was tampered with" | Verify file integrity, check for corruption |
| "Password incorrect" | Verify correct password file or environment variable |
| "Certificate chain error" | Ensure full chain is included in keystore |
| "APK not aligned" | Run zipalign before signing |
| "V2 signature invalid" | Use apksigner, not jarsigner |
| "Key too weak" | Generate new key with larger key size (min 2048) |
| "Certificate expired" | Generate new key and rotate |

---

**Document Owner:** Security Team  
**Review Cycle:** Quarterly  
**Next Review:** 2026-05-14  
**Distribution:** Security Team, DevOps, Mobile Team Leads
