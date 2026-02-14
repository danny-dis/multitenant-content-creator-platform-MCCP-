# CI/CD Pipeline Overview

## Table of Contents
1. [Introduction](#introduction)
2. [Pipeline Architecture](#pipeline-architecture)
3. [Build Variants](#build-variants)
4. [Environment Configuration](#environment-configuration)
5. [Secrets Management](#secrets-management)
6. [Artifact Management](#artifact-management)
7. [Pipeline Stages](#pipeline-stages)
8. [Triggers and Branching Strategy](#triggers-and-branching-strategy)
9. [Troubleshooting](#troubleshooting)

---

## Introduction

This document provides a comprehensive overview of the CI/CD pipeline for the Multi-Tenant Android Creator Platform. The pipeline automates the build, test, and deployment processes across multiple environments (development, staging, and production).

### Supported CI/CD Platforms
- **GitHub Actions** - Primary CI/CD platform
- **GitLab CI/CD** - Alternative platform
- **Fastlane** - Mobile automation tool for local and CI builds

### Key Features
- Automated builds on code push
- Multi-environment support (dev, staging, production)
- Automated APK signing
- Artifact versioning and retention
- Test automation (unit and instrumented tests)
- Firebase App Distribution integration
- Google Play Store deployment
- Slack notifications

---

## Pipeline Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      CI/CD Pipeline Flow                        │
└─────────────────────────────────────────────────────────────────┘

Push/PR ────────▶ Validate ────────▶ Test ────────▶ Build
    │                │                 │               │
    │                ▼                 ▼               ▼
    │           ┌─────────┐      ┌──────────┐    ┌──────────┐
    │           │ Lint    │      │ Unit     │    │ Debug    │
    │           │ Ktlint  │      │ Tests    │    │ Staging  │
    │           │ Detekt  │      │ Coverage │    │ Prod     │
    │           └─────────┘      └──────────┘    └──────────┘
    │                                                   │
    ▼                                                   ▼
┌──────────┐                                    ┌──────────┐
│ Security │                                    │   Sign   │
│   Scan   │                                    └──────────┘
└──────────┘                                           │
                                                       ▼
                                               ┌──────────────┐
                                               │   Deploy     │
                                               │ • Firebase   │
                                               │ • Play Store │
                                               │ • GitHub     │
                                               └──────────────┘
                                                       │
                                                       ▼
                                               ┌──────────────┐
                                               │   Notify     │
                                               │   (Slack)    │
                                               └──────────────┘
```

### Pipeline Components

| Component | Purpose | Platform |
|-----------|---------|----------|
| Validation | Code quality checks (lint, ktlint, detekt) | GitHub Actions / GitLab CI |
| Testing | Unit tests and coverage | GitHub Actions / GitLab CI |
| Building | Compile APKs for different variants | GitHub Actions / GitLab CI |
| Signing | Sign APKs with release keys | GitHub Actions / GitLab CI |
| Deployment | Distribute to Firebase/Play Store | Fastlane / GitHub Actions |
| Notification | Slack alerts for build status | GitHub Actions / GitLab CI |

---

## Build Variants

### Debug Variant
- **Purpose**: Development and testing
- **Optimization**: Disabled
- **ProGuard**: Disabled
- **Signing**: Debug keystore
- **API URL**: Development/Local

### Staging Variant
- **Purpose**: Internal testing and QA
- **Optimization**: Enabled
- **ProGuard**: Enabled (with mapping)
- **Signing**: Release keystore
- **API URL**: Staging environment

### Production Variant
- **Purpose**: End-user releases
- **Optimization**: Enabled
- **ProGuard**: Enabled (with mapping)
- **Signing**: Release keystore
- **API URL**: Production environment

### Build Matrix

| Environment | Build Type | Signing | Distribution |
|-------------|-----------|---------|--------------|
| Development | Debug | Debug Key | Artifact only |
| Staging | Release | Release Key | Firebase App Distribution |
| Production | Release | Release Key | Google Play Store |

---

## Environment Configuration

### Environment Variables

Each environment requires specific configuration:

#### Development
```bash
API_BASE_URL=https://api-dev.creatorplatform.com
FIREBASE_CONFIG=dev_config
ENABLE_LOGGING=true
ENABLE_CRASHLYTICS=false
```

#### Staging
```bash
API_BASE_URL=https://api-staging.creatorplatform.com
FIREBASE_CONFIG=staging_config
ENABLE_LOGGING=true
ENABLE_CRASHLYTICS=true
```

#### Production
```bash
API_BASE_URL=https://api.creatorplatform.com
FIREBASE_CONFIG=prod_config
ENABLE_LOGGING=false
ENABLE_CRASHLYTICS=true
```

### Build Configuration Files

```
app/src/
├── main/                    # Shared code
├── debug/                   # Debug-specific
│   └── res/values/
│       └── config.xml
├── staging/                 # Staging-specific
│   └── res/values/
│       └── config.xml
└── production/              # Production-specific
    └── res/values/
        └── config.xml
```

### Gradle Build Types

```kotlin
android {
    buildTypes {
        debug {
            isDebuggable = true
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
        }
        
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    
    flavorDimensions += "environment"
    
    productFlavors {
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            buildConfigField("String", "API_BASE_URL", """""" + STAGING_API_URL + """""")
        }
        
        create("production") {
            dimension = "environment"
            buildConfigField("String", "API_BASE_URL", """""" + PRODUCTION_API_URL + """""")
        }
    }
}
```

---

## Secrets Management

### Required Secrets

| Secret Name | Description | Platform |
|------------|-------------|----------|
| `KEYSTORE_BASE64` | Base64-encoded release keystore | GitHub/GitLab |
| `KEYSTORE_PASSWORD` | Keystore password | GitHub/GitLab |
| `KEY_ALIAS` | Key alias | GitHub/GitLab |
| `KEY_PASSWORD` | Key password | GitHub/GitLab |
| `STAGING_API_URL` | Staging API endpoint | GitHub/GitLab |
| `PRODUCTION_API_URL` | Production API endpoint | GitHub/GitLab |
| `FIREBASE_STAGING_APP_ID` | Firebase App ID (Staging) | GitHub/GitLab |
| `FIREBASE_PRODUCTION_APP_ID` | Firebase App ID (Production) | GitHub/GitLab |
| `FIREBASE_SERVICE_ACCOUNT` | Firebase service account JSON | GitHub/GitLab |
| `PLAY_STORE_SERVICE_ACCOUNT` | Google Play service account JSON | GitHub/GitLab |
| `SLACK_WEBHOOK_URL` | Slack incoming webhook URL | GitHub/GitLab |
| `GITHUB_TOKEN` | GitHub personal access token | GitHub/GitLab |

### Setting Up Secrets

#### GitHub Actions
1. Go to **Settings** → **Secrets and variables** → **Actions**
2. Click **New repository secret**
3. Add each secret with its corresponding value

#### GitLab CI/CD
1. Go to **Settings** → **CI/CD** → **Variables**
2. Click **Add variable**
3. Add each variable with its corresponding value
4. Mark sensitive variables as **Protected** and **Masked**

### Keystore Management

#### Creating a Keystore
```bash
keytool -genkey -v \
  -keystore release.keystore \
  -alias your_alias \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000
```

#### Encoding for CI/CD
```bash
# Encode keystore to base64
base64 -i release.keystore -o release.keystore.base64

# Decode in CI/CD
echo "$KEYSTORE_BASE64" | base64 -d > app/release.keystore
```

### Security Best Practices

1. **Never commit secrets** to the repository
2. **Use environment-specific** secrets for different branches
3. **Rotate secrets** periodically
4. **Use protected branches** for production secrets
5. **Enable secret scanning** in repository settings
6. **Use GitHub/GitLab environments** for additional protection

---

## Artifact Management

### Artifact Naming Convention

```
creator-platform-{version}-{variant}-{timestamp}.apk

Examples:
- creator-platform-1.2.3-staging-20250115.apk
- creator-platform-1.2.3-production-20250115.apk
- creator-platform-1.2.3-debug-20250115.apk
```

### Artifact Retention Policies

| Environment | Retention Period | Storage Location |
|-------------|------------------|------------------|
| Debug | 7 days | GitHub/GitLab Artifacts |
| Staging | 30 days | GitHub/GitLab Artifacts + Firebase |
| Production | 90 days | GitHub/GitLab Artifacts + Play Store |

### Artifact Storage

#### GitHub Actions
- Stored in GitHub's artifact storage
- Accessible via Actions tab
- Downloadable for 90 days (configurable)

#### GitLab CI/CD
- Stored in GitLab's artifact storage
- Accessible via pipeline details
- Downloadable based on retention policy

#### Firebase App Distribution
- Stores staging builds
- Accessible to registered testers
- Keeps last 100 releases

#### Google Play Store
- Stores all production releases
- Accessible via Play Console
- Permanent storage

### Version Management

#### Semantic Versioning
Format: `MAJOR.MINOR.PATCH[-prerelease]`

- **MAJOR**: Breaking changes
- **MINOR**: New features (backward compatible)
- **PATCH**: Bug fixes
- **prerelease**: alpha, beta, rc

#### Version Code Strategy
```kotlin
// Version code format: YYMMDDBBB
// YY = Year (last 2 digits)
// MM = Month
// DD = Day
// BBB = Build number (daily)
// Example: 240115001 = Jan 15, 2024, Build 1

val versionCode = SimpleDateFormat("yyMMdd", Locale.US)
    .format(Date())
    .toInt() * 1000 + buildNumber
```

---

## Pipeline Stages

### 1. Pre-Check (Validation)
**Duration**: 2-5 minutes

```yaml
Jobs:
  - ktlint: Kotlin code style checking
  - lint: Android lint analysis
  - detekt: Static analysis for Kotlin
```

**Purpose**: Ensure code quality before building

**Failure Action**: Block subsequent stages

### 2. Unit Tests
**Duration**: 5-15 minutes

```yaml
Parallel Jobs:
  - unit_tests_app: App module tests
  - unit_tests_core: Core module tests
  - unit_tests_data: Data module tests
  - unit_tests_domain: Domain module tests
  - coverage: Test coverage report
```

**Purpose**: Verify functionality through automated tests

**Failure Action**: Block build stages

### 3. Build
**Duration**: 5-20 minutes

```yaml
Jobs:
  - build_debug: Fast debug build (PRs only)
  - build_staging: Staging release build
  - build_production: Production release build
```

**Purpose**: Compile APKs for distribution

**Optimization**: Parallel builds for different variants

### 4. Sign
**Duration**: 1-2 minutes

```yaml
Jobs:
  - sign_staging: Sign staging APK
  - sign_production: Sign production APK
```

**Purpose**: Apply release signatures

**Tools**: jarsigner, apksigner

### 5. Deploy
**Duration**: 2-5 minutes

```yaml
Jobs:
  - deploy_firebase_staging: Upload to Firebase
  - deploy_play_store_internal: Upload to Play Store (Internal)
  - deploy_github_release: Create GitHub release
```

**Purpose**: Distribute builds to testers and users

### 6. Notify
**Duration**: < 1 minute

```yaml
Jobs:
  - notify_slack: Send Slack notifications
```

**Purpose**: Inform team of build status

---

## Triggers and Branching Strategy

### Branch Structure

```
main (production)
  ↑
develop (staging)
  ↑
feature/* (feature development)
  ↑
hotfix/* (emergency fixes)
  ↑
release/* (release preparation)
```

### Pipeline Triggers

| Trigger | Branch | Pipeline | Purpose |
|---------|--------|----------|---------|
| Pull Request | any | Pre-check + Unit Tests + Debug Build | Validation |
| Push | develop | Full Staging Pipeline | Staging deployment |
| Push | main | Full Production Pipeline | Production deployment |
| Push | release/* | Full Staging Pipeline | Release testing |
| Tag | v* | Production + GitHub Release | Production release |

### Workflow Rules

```yaml
# Run on:
- Pull requests to main/develop
- Pushes to main (production)
- Pushes to develop (staging)
- Pushes to release/* branches
- Tags starting with 'v'

# Skip on:
- Draft pull requests
- [skip ci] in commit message
- Documentation-only changes
```

### Tagging Strategy

```bash
# Regular release
git tag -a v1.2.3 -m "Release version 1.2.3"

# Pre-release versions
git tag -a v1.2.3-beta.1 -m "Beta release 1.2.3-beta.1"
git tag -a v1.2.3-rc.1 -m "Release candidate 1.2.3-rc.1"

# Push tags
git push origin v1.2.3
```

---

## Troubleshooting

### Common Issues

#### 1. Build Failures

**Problem**: Gradle build fails
**Solutions**:
- Check Gradle wrapper version
- Clear Gradle cache: `./gradlew clean`
- Verify dependencies in `build.gradle.kts`
- Check Java version compatibility

#### 2. Signing Failures

**Problem**: APK signing fails
**Solutions**:
- Verify keystore is properly decoded
- Check keystore password and alias
- Ensure keystore file path is correct
- Verify key validity period

#### 3. Test Failures

**Problem**: Unit tests fail
**Solutions**:
- Run tests locally: `./gradlew test`
- Check test dependencies
- Verify mock configurations
- Review test coverage reports

#### 4. Deployment Failures

**Problem**: Firebase/Play Store upload fails
**Solutions**:
- Verify service account credentials
- Check app ID configuration
- Ensure proper permissions
- Review API quotas

#### 5. Cache Issues

**Problem**: Build cache corruption
**Solutions**:
- Clear GitHub Actions cache
- Invalidate GitLab CI cache
- Clear local Gradle cache: `rm -rf ~/.gradle/caches`
- Update cache key version

### Debug Commands

```bash
# Run specific lane
fastlane android build_debug

# Run with verbose output
fastlane android build_debug --verbose

# Check environment variables
printenv | grep -i android

# Verify keystore
keytool -list -v -keystore app/release.keystore

# Analyze APK
aapt dump badging app/build/outputs/apk/debug/app-debug.apk
```

### Support Resources

- **GitHub Actions Docs**: https://docs.github.com/en/actions
- **GitLab CI Docs**: https://docs.gitlab.com/ee/ci/
- **Fastlane Docs**: https://docs.fastlane.tools/
- **Android Developer Docs**: https://developer.android.com/studio/build

---

## Maintenance

### Regular Tasks

| Task | Frequency | Owner |
|------|-----------|-------|
| Rotate signing keys | Annually | Security Team |
| Update dependencies | Monthly | Dev Team |
| Review artifact retention | Quarterly | DevOps |
| Audit secrets | Quarterly | Security Team |
| Update CI images | Monthly | DevOps |

### Performance Optimization

1. **Gradle Build Cache**: Enable remote build cache
2. **Dependency Caching**: Cache downloaded dependencies
3. **Parallel Jobs**: Run independent jobs in parallel
4. **Selective Builds**: Only build affected modules
5. **Docker Images**: Use pre-built CI images

---

## Appendix

### A. Fastlane Commands Quick Reference

```bash
# Build commands
fastlane android build_debug
fastlane android build_staging
fastlane android build_production

# Test commands
fastlane android test
fastlane android lint
fastlane android quality

# Deployment commands
fastlane android deploy_staging
fastlane android deploy_internal
fastlane android deploy_production

# Utility commands
fastlane android clean
fastlane android bump_version type:minor
```

### B. GitHub Actions Variables

| Variable | Description |
|----------|-------------|
| `github.ref` | Git ref |
| `github.sha` | Commit SHA |
| `github.actor` | Username who triggered |
| `github.event_name` | Event type |
| `github.run_id` | Unique run ID |

### C. GitLab CI Variables

| Variable | Description |
|----------|-------------|
| `CI_COMMIT_REF_NAME` | Branch/tag name |
| `CI_COMMIT_SHA` | Commit SHA |
| `CI_COMMIT_SHORT_SHA` | Short SHA |
| `CI_PIPELINE_ID` | Pipeline ID |
| `CI_JOB_NAME` | Job name |

---

## Contact

For questions or issues with the CI/CD pipeline:

- **DevOps Team**: devops@company.com
- **Mobile Team**: mobile@company.com
- **Slack Channel**: #mobile-builds
