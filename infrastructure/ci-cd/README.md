# Creator Platform - CI/CD Configuration

## Overview

This directory contains CI/CD pipeline configurations for the Multi-Tenant Android Creator Platform.

## Directory Structure

```
infrastructure/ci-cd/
├── github-actions.yml      # GitHub Actions workflow
├── gitlab-ci.yml          # GitLab CI/CD configuration
├── fastlane/              # Fastlane automation
│   ├── Fastfile          # Fastlane lanes
│   └── Appfile           # App metadata
├── config/               # Build configuration
│   └── build_config.yml  # Build settings
└── README.md             # This file
```

## Quick Start

### GitHub Actions

1. Copy `github-actions.yml` to `.github/workflows/`
2. Configure secrets in GitHub repository settings
3. Push to trigger the pipeline

### GitLab CI/CD

1. Copy `gitlab-ci.yml` to project root as `.gitlab-ci.yml`
2. Configure CI/CD variables in GitLab project settings
3. Push to trigger the pipeline

### Fastlane (Local Development)

```bash
# Install Fastlane
gem install fastlane

# Navigate to Android directory
cd android

# Run lanes
fastlane android build_debug
fastlane android build_staging
fastlane android deploy_staging
```

## Required Secrets

See `docs/cicd/pipeline-overview.md` for complete list of required secrets.

## Support

For detailed documentation, see `docs/cicd/pipeline-overview.md`.
