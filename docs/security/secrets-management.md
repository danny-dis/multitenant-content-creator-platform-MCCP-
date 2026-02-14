# Secrets Management Guide

## Overview

This document outlines the secure handling of signing secrets and credentials for the multi-tenant Android creator platform. It covers CI/CD integration, local development setup, and rotation procedures.

**Version:** 1.0  
**Last Updated:** 2026-02-14  
**Classification:** Internal - Confidential  

---

## Table of Contents

1. [Principles](#principles)
2. [Secrets Inventory](#secrets-inventory)
3. [Local Development Setup](#local-development-setup)
4. [CI/CD Secrets Handling](#cicd-secrets-handling)
5. [Environment Variable Strategy](#environment-variable-strategy)
6. [Secret Rotation](#secret-rotation)
7. [Troubleshooting](#troubleshooting)

---

## Principles

### Core Security Principles

1. **Never commit secrets to version control**
   - Keystore files
   - Passwords
   - API keys
   - Private certificates

2. **Use environment variables for configuration**
   - Secrets injected at runtime
   - Different values per environment
   - No hardcoded credentials

3. **Principle of least privilege**
   - Minimal access to secrets
   - Role-based permissions
   - Regular access reviews

4. **Defense in depth**
   - Encryption at rest
   - Encryption in transit
   - Access logging
   - Audit trails

### Secrets Classification

| Level | Examples | Storage |
|-------|----------|---------|
| **Critical** | Production signing keys | HSM + Vault |
| **High** | Staging keys, database passwords | Encrypted vault |
| **Medium** | API keys, service tokens | Secret manager |
| **Low** | Debug configs, non-prod URLs | Environment files |

---

## Secrets Inventory

### Android Signing Secrets

| Secret Name | Environment | Rotation Frequency | Storage |
|-------------|-------------|-------------------|---------|
| `PRODUCTION_KEYSTORE_FILE` | Production | 12 months | Vault + HSM |
| `PRODUCTION_KEYSTORE_PASSWORD` | Production | 12 months | Vault |
| `PRODUCTION_KEY_ALIAS` | Production | Static | Vault |
| `PRODUCTION_KEY_PASSWORD` | Production | 12 months | Vault |
| `STAGING_KEYSTORE_FILE` | Staging | 6 months | Vault |
| `STAGING_KEYSTORE_PASSWORD` | Staging | 6 months | Vault |
| `STAGING_KEY_ALIAS` | Staging | Static | Vault |
| `STAGING_KEY_PASSWORD` | Staging | 6 months | Vault |
| `PLAY_UPLOAD_KEYSTORE_FILE` | Play Store | On demand | Vault |
| `PLAY_UPLOAD_KEYSTORE_PASSWORD` | Play Store | On demand | Vault |
| `PLAY_UPLOAD_KEY_ALIAS` | Play Store | Static | Vault |
| `PLAY_UPLOAD_KEY_PASSWORD` | Play Store | On demand | Vault |

### Infrastructure Secrets

| Secret Name | Purpose | Rotation |
|-------------|---------|----------|
| `AWS_ACCESS_KEY_ID` | CI/CD AWS access | 90 days |
| `AWS_SECRET_ACCESS_KEY` | CI/CD AWS access | 90 days |
| `VAULT_TOKEN` | Secrets retrieval | Per session |
| `GITHUB_TOKEN` | Repository access | Per workflow |
| `SLACK_WEBHOOK_URL` | Notifications | On compromise |

---

## Local Development Setup

### 1. Environment File Structure

Create `.env.local` in project root (already in `.gitignore`):

```bash
# .env.local
# Copy from .env.template and fill in values
# NEVER commit this file!

# ============================================
# DEBUG KEYS (Optional - defaults to Android debug)
# ============================================
DEBUG_KEYSTORE_FILE=/home/dev/.android/debug.keystore
DEBUG_KEYSTORE_PASSWORD=android
DEBUG_KEY_ALIAS=androiddebugkey
DEBUG_KEY_PASSWORD=android

# ============================================
# STAGING KEYS (Required for staging builds)
# ============================================
STAGING_KEYSTORE_FILE=/secure/staging.keystore
STAGING_KEYSTORE_PASSWORD=<from-vault>
STAGING_KEY_ALIAS=creator-platform-staging
STAGING_KEY_PASSWORD=<from-vault>

# ============================================
# PRODUCTION KEYS (Never use locally unless necessary)
# ============================================
# These should ONLY be set in CI/CD
# PRODUCTION_KEYSTORE_FILE=/secure/production.keystore
# PRODUCTION_KEYSTORE_PASSWORD=<from-vault>
# PRODUCTION_KEY_ALIAS=creator-platform-production
# PRODUCTION_KEY_PASSWORD=<from-vault>

# ============================================
# API KEYS AND TOKENS
# ============================================
API_BASE_URL=https://api.staging.company.com
API_KEY=<your-api-key>
ANALYTICS_KEY=<analytics-key>
```

### 2. Loading Environment Variables

#### Option A: direnv (Recommended)

Install direnv for automatic environment loading:

```bash
# Install direnv
# macOS:
brew install direnv

# Ubuntu/Debian:
sudo apt-get install direnv

# Add to shell (~/.bashrc or ~/.zshrc)
eval "$(direnv hook bash)"

# Allow directory
 direnv allow
```

Create `.envrc` in project root:

```bash
# .envrc
# This file can be committed (no secrets here)
# It loads .env.local which should NOT be committed

if [ -f .env.local ]; then
    dotenv .env.local
fi

# Or load from 1Password
# export STAGING_KEYSTORE_PASSWORD=$(op read "op://vault/staging-keystore/password")
```

#### Option B: Manual Loading

```bash
# Load environment variables
export $(cat .env.local | grep -v '^#' | xargs)

# Verify loaded
echo $STAGING_KEYSTORE_PASSWORD
```

#### Option C: 1Password CLI

```bash
# Install 1Password CLI
brew install 1password-cli

# Sign in
op signin

# Load secrets
export STAGING_KEYSTORE_PASSWORD=$(op read "op://Engineering/Android-Staging-Keystore/password")
export STAGING_KEY_PASSWORD=$(op read "op://Engineering/Android-Staging-Key/password")
```

### 3. Secure Storage Locations

#### Recommended Directory Structure

```
~/.secrets/
├── android/
│   ├── staging/
│   │   ├── staging.keystore
│   │   └── staging-key.pass    # chmod 600
│   ├── production/
│   │   └── README.md           # Points to HSM/Vault
│   └── debug/
│       └── shared-debug.keystore
├── api-keys/
│   └── service-accounts/
└── README.md
```

Set proper permissions:

```bash
# Create directory
mkdir -p ~/.secrets/android/staging

# Set restrictive permissions
chmod 700 ~/.secrets
chmod 700 ~/.secrets/android
chmod 600 ~/.secrets/android/staging/*

# Verify
ls -la ~/.secrets/android/staging/
# Should show: -rw------- (owner read/write only)
```

### 4. IDE Configuration

#### Android Studio

**Do NOT store secrets in `local.properties`!** Instead:

1. Use environment variables in `build.gradle`:
```gradle
signingConfigs {
    staging {
        storeFile file(System.getenv('STAGING_KEYSTORE_FILE'))
        storePassword System.getenv('STAGING_KEYSTORE_PASSWORD')
    }
}
```

2. Configure environment in Run Configuration:
   - Run → Edit Configurations
   - Select your app configuration
   - Environment variables: `STAGING_KEYSTORE_FILE=/path/to/keystore;STAGING_KEYSTORE_PASSWORD=***`

#### VS Code

Use the EnvFile extension:

1. Install "EnvFile" extension
2. Create `.vscode/launch.json`:
```json
{
    "version": "0.2.0",
    "configurations": [
        {
            "type": "android",
            "request": "launch",
            "name": "Launch Android",
            "envFile": "${workspaceFolder}/.env.local"
        }
    ]
}
```

---

## CI/CD Secrets Handling

### 1. GitHub Actions

#### Repository Secrets Setup

1. Navigate to: Settings → Secrets and variables → Actions
2. Add repository secrets:
   - `STAGING_KEYSTORE_PASSWORD`
   - `STAGING_KEY_PASSWORD`
   - `PRODUCTION_KEYSTORE_PASSWORD`
   - `PRODUCTION_KEY_PASSWORD`

#### Workflow Configuration

```yaml
# .github/workflows/build-android.yml
name: Build Android

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  build-staging:
    runs-on: ubuntu-latest
    environment: staging
    
    steps:
      - uses: actions/checkout@v4
      
      - name: Set up JDK
        uses: actions/setup-java@v4
        with:
          java-version: '17'
          distribution: 'temurin'
          
      - name: Setup Android SDK
        uses: android-actions/setup-android@v3
        
      - name: Decode Keystore
        env:
          STAGING_KEYSTORE_BASE64: ${{ secrets.STAGING_KEYSTORE_BASE64 }}
        run: |
          mkdir -p keystores/staging
          echo "$STAGING_KEYSTORE_BASE64" | base64 -d > keystores/staging/staging.keystore
          
      - name: Build Staging
        env:
          STAGING_KEYSTORE_FILE: ${{ github.workspace }}/keystores/staging/staging.keystore
          STAGING_KEYSTORE_PASSWORD: ${{ secrets.STAGING_KEYSTORE_PASSWORD }}
          STAGING_KEY_ALIAS: ${{ secrets.STAGING_KEY_ALIAS }}
          STAGING_KEY_PASSWORD: ${{ secrets.STAGING_KEY_PASSWORD }}
        run: ./gradlew assembleStaging
        
      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: staging-apk
          path: app/build/outputs/apk/staging/*.apk
          
      - name: Cleanup
        if: always()
        run: rm -rf keystores/

  build-production:
    runs-on: ubuntu-latest
    environment: production
    needs: build-staging
    if: github.ref == 'refs/heads/main'
    
    steps:
      - uses: actions/checkout@v4
      
      - name: Setup Build Environment
        uses: ./.github/actions/setup-android-build
        
      - name: Retrieve Production Keystore
        env:
          VAULT_ADDR: ${{ secrets.VAULT_ADDR }}
          VAULT_TOKEN: ${{ secrets.VAULT_TOKEN }}
        run: |
          # Fetch from HashiCorp Vault
          vault kv get -format=json secret/android-signing/production | \
            jq -r '.data.data.keystore_base64' | base64 -d > production.keystore
            
          # Or fetch from AWS Secrets Manager
          aws secretsmanager get-secret-value \
            --secret-id android/production/keystore \
            --query SecretBinary \
            --output text | base64 -d > production.keystore
            
      - name: Build Production
        env:
          PRODUCTION_KEYSTORE_FILE: ${{ github.workspace }}/production.keystore
          PRODUCTION_KEYSTORE_PASSWORD: ${{ secrets.PRODUCTION_KEYSTORE_PASSWORD }}
          PRODUCTION_KEY_ALIAS: ${{ secrets.PRODUCTION_KEY_ALIAS }}
          PRODUCTION_KEY_PASSWORD: ${{ secrets.PRODUCTION_KEY_PASSWORD }}
        run: ./gradlew assembleRelease
        
      - name: Verify Signature
        run: |
          apksigner verify -v app/build/outputs/apk/release/*.apk
          
      - name: Upload to Play Store
        uses: r0adkll/upload-google-play@v1
        with:
          serviceAccountJsonPlainText: ${{ secrets.PLAY_SERVICE_ACCOUNT_JSON }}
          packageName: com.company.creatorplatform
          releaseFiles: app/build/outputs/apk/release/*.apk
          track: internal
```

### 2. Azure DevOps

```yaml
# azure-pipelines.yml
trigger:
  - main
  - develop

variables:
  - group: android-signing-secrets

stages:
  - stage: BuildStaging
    jobs:
      - job: Build
        pool:
          vmImage: 'ubuntu-latest'
        steps:
          - task: DownloadSecureFile@1
            name: stagingKeystore
            inputs:
              secureFile: 'staging.keystore'
              
          - task: Gradle@3
            inputs:
              gradleWrapperFile: 'gradlew'
              tasks: 'assembleStaging'
              options: >
                -Pandroid.injected.signing.store.file=$(stagingKeystore.secureFilePath)
                -Pandroid.injected.signing.store.password=$(STAGING_KEYSTORE_PASSWORD)
                -Pandroid.injected.signing.key.alias=$(STAGING_KEY_ALIAS)
                -Pandroid.injected.signing.key.password=$(STAGING_KEY_PASSWORD)
                
          - task: PublishBuildArtifacts@1
            inputs:
              pathtoPublish: '$(Build.SourcesDirectory)/app/build/outputs/apk/staging'
              artifactName: 'staging-apk'
```

### 3. GitLab CI

```yaml
# .gitlab-ci.yml
stages:
  - build
  - sign
  - deploy

variables:
  GRADLE_OPTS: "-Dorg.gradle.daemon=false"

before_script:
  - export GRADLE_USER_HOME=`pwd`/.gradle

build:staging:
  stage: build
  script:
    - ./gradlew assembleStaging
  artifacts:
    paths:
      - app/build/outputs/apk/staging/
  only:
    - develop

sign:staging:
  stage: sign
  dependencies:
    - build:staging
  script:
    # Decode keystore from CI/CD variable
    - echo "$STAGING_KEYSTORE_BASE64" | base64 -d > staging.keystore
    
    # Sign APK
    - |
      apksigner sign \
        --ks staging.keystore \
        --ks-key-alias $STAGING_KEY_ALIAS \
        --ks-pass pass:$STAGING_KEYSTORE_PASSWORD \
        --key-pass pass:$STAGING_KEY_PASSWORD \
        --out app-signed.apk \
        app/build/outputs/apk/staging/app-staging-unsigned.apk
    
    # Verify
    - apksigner verify -v app-signed.apk
  artifacts:
    paths:
      - app-signed.apk
  secrets:
    STAGING_KEYSTORE_PASSWORD:
      vault: engineering/android/staging-keystore-password@secrets
    STAGING_KEY_PASSWORD:
      vault: engineering/android/staging-key-password@secrets
```

### 4. Jenkins

```groovy
// Jenkinsfile
pipeline {
    agent any
    
    environment {
        STAGING_KEYSTORE = credentials('staging-keystore')
        STAGING_KEYSTORE_PASSWORD = credentials('staging-keystore-password')
        STAGING_KEY_ALIAS = 'creator-platform-staging'
        STAGING_KEY_PASSWORD = credentials('staging-key-password')
    }
    
    stages {
        stage('Build') {
            steps {
                sh './gradlew assembleStaging'
            }
        }
        
        stage('Sign') {
            steps {
                sh '''
                    apksigner sign \
                        --ks $STAGING_KEYSTORE \
                        --ks-key-alias $STAGING_KEY_ALIAS \
                        --ks-pass env:STAGING_KEYSTORE_PASSWORD \
                        --key-pass env:STAGING_KEY_PASSWORD \
                        --out app-signed.apk \
                        app/build/outputs/apk/staging/app-staging-unsigned.apk
                '''
            }
        }
        
        stage('Verify') {
            steps {
                sh 'apksigner verify -v app-signed.apk'
            }
        }
    }
    
    post {
        always {
            cleanWs()
        }
    }
}
```

### 5. CircleCI

```yaml
# .circleci/config.yml
version: 2.1

orbs:
  android: circleci/android@2.3.0

jobs:
  build-and-sign:
    executor:
      name: android/android-machine
      tag: 2023.07.1
      
    steps:
      - checkout
      
      - android/restore-gradle-cache
      
      - run:
          name: Decode Keystore
          command: |
            echo $STAGING_KEYSTORE_BASE64 | base64 -d > staging.keystore
            
      - run:
          name: Build Staging
          command: ./gradlew assembleStaging
          environment:
            STAGING_KEYSTORE_FILE: staging.keystore
            STAGING_KEYSTORE_PASSWORD: $STAGING_KEYSTORE_PASSWORD
            STAGING_KEY_ALIAS: $STAGING_KEY_ALIAS
            STAGING_KEY_PASSWORD: $STAGING_KEY_PASSWORD
            
      - run:
          name: Verify Signature
          command: apksigner verify -v app/build/outputs/apk/staging/*.apk
          
      - android/save-gradle-cache
      
      - store_artifacts:
          path: app/build/outputs/apk/staging/
          
      - persist_to_workspace:
          root: app/build/outputs/apk/staging/
          paths:
            - "*.apk"

workflows:
  version: 2
  build:
    jobs:
      - build-and-sign:
          context: android-signing
```

---

## Environment Variable Strategy

### 1. Variable Naming Convention

```
{ENVIRONMENT}_{RESOURCE}_{ATTRIBUTE}

Examples:
- PRODUCTION_KEYSTORE_PASSWORD
- STAGING_KEY_ALIAS
- PLAY_UPLOAD_KEYSTORE_FILE
- DEBUG_KEY_PASSWORD
```

### 2. Environment-Specific Values

| Variable | Development | Staging | Production |
|----------|-------------|---------|------------|
| `KEYSTORE_FILE` | `~/.android/debug.keystore` | Vault path | HSM path |
| `KEYSTORE_PASSWORD` | `android` | From Vault | From HSM |
| `API_BASE_URL` | `http://localhost:8080` | `https://api.staging...` | `https://api.production...` |
| `LOG_LEVEL` | `DEBUG` | `INFO` | `WARN` |

### 3. Configuration Hierarchy

```
Priority (highest to lowest):

1. Command-line arguments
2. Environment variables
3. .env.local file
4. .env file (committed defaults)
5. Build configuration defaults
```

### 4. Secure Environment Loading Script

```bash
#!/bin/bash
# load-env.sh

ENVIRONMENT="${1:-development}"

# Load base environment
if [ -f .env ]; then
    export $(grep -v '^#' .env | xargs)
fi

# Load environment-specific overrides
if [ -f .env.${ENVIRONMENT} ]; then
    export $(grep -v '^#' .env.${ENVIRONMENT} | xargs)
fi

# Load local overrides (never committed)
if [ -f .env.local ]; then
    export $(grep -v '^#' .env.local | xargs)
fi

# Load from vault if available
if command -v vault &> /dev/null && [ -n "${VAULT_TOKEN:-}" ]; then
    echo "Loading secrets from Vault..."
    vault kv get -format=json secret/android/${ENVIRONMENT} | \
        jq -r '.data.data | to_entries[] | "\(.key)=\(.value)"' | \
        while read line; do
            export "$line"
        done
fi

echo "Environment loaded: $ENVIRONMENT"
```

---

## Secret Rotation

### 1. Rotation Schedule

| Secret Type | Rotation Frequency | Trigger |
|-------------|-------------------|---------|
| Signing keys | Per environment policy | Scheduled |
| CI/CD tokens | 90 days | Scheduled |
| API keys | 90 days | Scheduled |
| Service accounts | 180 days | Scheduled |
| Passwords | On personnel change | Event-driven |

### 2. Automated Rotation with GitHub Actions

```yaml
# .github/workflows/rotate-secrets.yml
name: Rotate Secrets

on:
  schedule:
    # Run monthly
    - cron: '0 0 1 * *'
  workflow_dispatch:

jobs:
  rotate-staging:
    runs-on: ubuntu-latest
    environment: staging
    
    steps:
      - name: Generate New Password
        id: generate
        run: |
          NEW_PASSWORD=$(openssl rand -base64 32)
          echo "::add-mask::$NEW_PASSWORD"
          echo "password=$NEW_PASSWORD" >> $GITHUB_OUTPUT
          
      - name: Update Secret
        uses: actions/github-script@v7
        with:
          script: |
            github.rest.actions.createOrUpdateRepoSecret({
              owner: context.repo.owner,
              repo: context.repo.repo,
              secret_name: 'STAGING_KEYSTORE_PASSWORD',
              encrypted_value: '${{ steps.generate.outputs.password }}'
            })
            
      - name: Update Keystore
        run: |
          # Download existing keystore
          # Change password
          # Upload new keystore
          echo "Keystore password updated"
          
      - name: Notify Team
        uses: slackapi/slack-github-action@v1
        with:
          payload: |
            {
              "text": "Staging secrets rotated successfully"
            }
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}
```

### 3. Manual Rotation Procedure

```bash
#!/bin/bash
# rotate-secret.sh

SECRET_NAME="$1"
NEW_VALUE="$2"

# GitHub
gh secret set "$SECRET_NAME" --body "$NEW_VALUE"

# Azure DevOps
az pipelines variable-group variable create \
    --group-id 1 \
    --name "$SECRET_NAME" \
    --secret true \
    --value "$NEW_VALUE"

# AWS Secrets Manager
aws secretsmanager put-secret-value \
    --secret-id "$SECRET_NAME" \
    --secret-string "$NEW_VALUE"

# HashiCorp Vault
vault kv put secret/android/staging "$SECRET_NAME"="$NEW_VALUE"
```

### 4. Emergency Rotation

```bash
#!/bin/bash
# emergency-rotation.sh

INCIDENT_ID="$1"

echo "🚨 EMERGENCY ROTATION: $INCIDENT_ID"

# Revoke current secrets
echo "Revoking current secrets..."
# Implementation depends on secret store

# Generate new secrets
echo "Generating new secrets..."
./generate-keys.sh creator-platform production

# Update all systems
# This is environment-specific

# Notify stakeholders
cat <<EOF | mail -s "URGENT: Emergency Secret Rotation - $INCIDENT_ID" security@company.com
Secrets have been rotated due to incident $INCIDENT_ID.

Actions taken:
- Old secrets revoked
- New secrets generated
- Systems updated

New certificates will be distributed separately.
EOF

echo "Emergency rotation complete"
```

---

## Troubleshooting

### Common Issues

#### Issue: "Keystore file not found"

```bash
# Check if file exists
ls -la $STAGING_KEYSTORE_FILE

# Check permissions
ls -l $STAGING_KEYSTORE_FILE

# Verify path is absolute
[[ $STAGING_KEYSTORE_FILE = /* ]] && echo "Absolute path" || echo "Relative path - use absolute path"
```

#### Issue: "Password incorrect"

```bash
# Verify password is set
echo "Password length: ${#STAGING_KEYSTORE_PASSWORD}"

# Check for whitespace
if [[ "$STAGING_KEYSTORE_PASSWORD" =~ [[:space:]] ]]; then
    echo "WARNING: Password contains whitespace"
fi

# Test with keytool
echo "$STAGING_KEYSTORE_PASSWORD" | keytool -list -keystore $STAGING_KEYSTORE_FILE
```

#### Issue: "Environment variable not set in CI"

```bash
# Debug: List all environment variables
env | grep -i staging

# Verify secret is configured in CI/CD platform
# GitHub Actions: Check Settings → Secrets
# Azure DevOps: Check Library → Variable Groups
# GitLab: Check Settings → CI/CD → Variables
```

#### Issue: "Secret committed to git"

```bash
# 1. Remove from history
git filter-branch --force --index-filter \
    "git rm --cached --ignore-unmatch path/to/secret" \
    --prune-empty --tag-name-filter cat -- --all

# 2. Force push (careful!)
git push origin --force --all

# 3. Rotate the secret immediately!
# Secret is compromised even if removed from history
```

### Security Checklist

Before committing code:

- [ ] No keystore files in commit
- [ ] No passwords in code
- [ ] No API keys in configuration files
- [ ] .env.local is in .gitignore
- [ ] No hardcoded credentials in tests
- [ ] CI/CD secrets are properly configured
- [ ] No secrets in log files

### Getting Help

| Issue Type | Contact |
|------------|---------|
| CI/CD pipeline failures | #devops Slack channel |
| Secret access issues | security@company.com |
| Key rotation requests | Create JIRA ticket: SEC-xxx |
| Emergency | On-call: +1-555-SEC-HELP |

---

## Quick Reference

### Environment Variable Template

```bash
# .env.local template
DEBUG_KEYSTORE_FILE=
DEBUG_KEYSTORE_PASSWORD=
DEBUG_KEY_ALIAS=
DEBUG_KEY_PASSWORD=

STAGING_KEYSTORE_FILE=
STAGING_KEYSTORE_PASSWORD=
STAGING_KEY_ALIAS=
STAGING_KEY_PASSWORD=

PRODUCTION_KEYSTORE_FILE=
PRODUCTION_KEYSTORE_PASSWORD=
PRODUCTION_KEY_ALIAS=
PRODUCTION_KEY_PASSWORD=
```

### Common Commands

```bash
# Generate secure password
openssl rand -base64 32

# Verify keystore
keytool -list -v -keystore file.keystore

# Sign APK
apksigner sign --ks keystore.jks --ks-key-alias key app.apk

# Verify APK signature
apksigner verify -v app.apk

# Get certificate fingerprint
keytool -list -v -keystore keystore.jks | grep SHA256
```

---

**Document Owner:** Security Team  
**Next Review:** 2026-05-14
