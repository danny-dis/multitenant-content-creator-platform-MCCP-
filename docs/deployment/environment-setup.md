# Environment Setup Guide

## Multi-Tenant Android Creator Platform

**Document Version:** 1.0  
**Last Updated:** 2026-02-14  
**Owner:** Platform Engineering Team

---

## Table of Contents

1. [Overview](#overview)
2. [Development Environment](#development-environment)
3. [Staging Environment](#staging-environment)
4. [Production Environment](#production-environment)
5. [Infrastructure Requirements](#infrastructure-requirements)
6. [Configuration Management](#configuration-management)
7. [Local Development Setup](#local-development-setup)
8. [Environment Validation](#environment-validation)

---

## Overview

This document provides comprehensive setup instructions for all environments supporting the Multi-Tenant Android Creator Platform.

### Environment Strategy

| Environment | Purpose | Data | Uptime SLA |
|-------------|---------|------|------------|
| Local | Development | Synthetic | N/A |
| Development | Feature testing | Synthetic | N/A |
| Staging | Pre-production | Anonymized production | 99% |
| Production | Live users | Real | 99.9% |

### Infrastructure Providers

- **Primary Cloud**: AWS (or Azure/GCP)
- **Container Orchestration**: Kubernetes (EKS)
- **Database**: PostgreSQL (RDS or managed)
- **Cache**: Redis (ElastiCache)
- **Object Storage**: S3
- **CDN**: CloudFront
- **DNS**: Route53

---

## Development Environment

### Prerequisites

- Docker Desktop 4.0+
- Docker Compose 2.0+
- kubectl 1.28+
- Node.js 20+
- Python 3.11+
- Git
- Android Studio (for mobile development)

### Local Setup

#### 1. Clone Repository

```bash
git clone https://github.com/mcccp/platform.git
cd platform
```

#### 2. Environment Configuration

```bash
# Copy environment template
cp .env.example .env

# Edit .env with local values
cat > .env << 'EOF'
# Application
APP_ENV=development
APP_NAME=MCCCP-Dev
DEBUG=true

# Database
DATABASE_URL=postgresql://mcccp:mcccp@localhost:5432/mcccp_dev
DATABASE_POOL_SIZE=10

# Redis
REDIS_URL=redis://localhost:6379/0

# Object Storage
STORAGE_ENDPOINT=localhost:9000
STORAGE_ACCESS_KEY=minioadmin
STORAGE_SECRET_KEY=minioadmin
STORAGE_BUCKET=mcccp-dev
STORAGE_USE_SSL=false

# JWT
JWT_SECRET=dev-jwt-secret-key-change-in-production
JWT_ALGORITHM=HS256
JWT_ACCESS_TOKEN_EXPIRE_MINUTES=30

# MPesa (sandbox)
MPESA_ENVIRONMENT=sandbox
MPESA_SHORTCODE=174379
MPESA_PASSKEY=bfb279f9aa9bdbcf158e97dd71a467cd2e0c893059b10f78e6b72ada1ed2c919
MPESA_CONSUMER_KEY=your_consumer_key
MPESA_CONSUMER_SECRET=your_consumer_secret

# Email (Mailhog for local)
SMTP_HOST=localhost
SMTP_PORT=1025
SMTP_USER=
SMTP_PASSWORD=

# Feature Flags
ENABLE_PAYMENTS=false
ENABLE_NOTIFICATIONS=true
EOF
```

#### 3. Start Local Infrastructure

```bash
# Start all services
docker-compose -f infrastructure/deployment/docker-compose.yml up -d

# Verify services are running
docker-compose ps

# Expected output:
# NAME                    STATUS
# mcccp-postgres          Up
# mcccp-redis             Up
# mcccp-minio             Up
# mcccp-rabbitmq          Up
# mcccp-mailhog           Up
```

#### 4. Initialize Database

```bash
# Run migrations
cd infrastructure/deployment/migration-scripts
alembic upgrade head

# Seed development data
python scripts/seed_dev_data.py
```

#### 5. Start Backend Services

```bash
# Auth Service
cd services/auth
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8001

# Content Service (new terminal)
cd services/content
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8002

# Payment Service (new terminal)
cd services/payment
npm install
npm run dev

# Tenant Service (new terminal)
cd services/tenant
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8004
```

#### 6. Start Landing Website

```bash
cd landing-site
npm install
npm run dev
# Access at http://localhost:3000
```

#### 7. Mobile App Setup

```bash
cd android

# Create local.properties
cat > local.properties << 'EOF'
sdk.dir=/Users/$USER/Library/Android/sdk
API_BASE_URL=http://10.0.2.2:8000
EOF

# Build debug APK
./gradlew assembleDebug

# Install on emulator or device
./gradlew installDebug
```

### Development URLs

| Service | URL | Credentials |
|---------|-----|-------------|
| Auth API | http://localhost:8001 | - |
| Content API | http://localhost:8002 | - |
| Payment API | http://localhost:8003 | - |
| Tenant API | http://localhost:8004 | - |
| Landing Site | http://localhost:3000 | - |
| PostgreSQL | localhost:5432 | mcccp/mcccp |
| Redis | localhost:6379 | - |
| MinIO Console | http://localhost:9001 | minioadmin/minioadmin |
| RabbitMQ | http://localhost:15672 | guest/guest |
| Mailhog | http://localhost:8025 | - |

---

## Staging Environment

### Infrastructure Overview

```
┌──────────────────────────────────────────────────────────────┐
│                     AWS Account: Staging                      │
├──────────────────────────────────────────────────────────────┤
│  VPC: 10.1.0.0/16                                            │
│  ┌────────────────────────────────────────────────────────┐  │
│  │  EKS Cluster (staging)                                 │  │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────┐       │  │
│  │  │  API Pods   │ │ Worker Pods │ │ Web Pods    │       │  │
│  │  │  (2-5)      │ │ (1-3)       │ │ (2)         │       │  │
│  │  └─────────────┘ └─────────────┘ └─────────────┘       │  │
│  └────────────────────────────────────────────────────────┘  │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │  RDS        │  │ ElastiCache │  │  S3 Buckets         │  │
│  │  PostgreSQL │  │  Redis      │  │  - Content          │  │
│  │  (db.t3.medium)│  (cache.t3.micro)│  - Assets           │  │
│  └─────────────┘  └─────────────┘  └─────────────────────┘  │
└──────────────────────────────────────────────────────────────┘
```

### Setup Instructions

#### 1. Infrastructure Provisioning

```bash
cd infrastructure/deployment/terraform

# Initialize Terraform
terraform init

# Select staging workspace
terraform workspace select staging || terraform workspace new staging

# Plan changes
terraform plan -var-file=environments/staging.tfvars

# Apply infrastructure
terraform apply -var-file=environments/staging.tfvars

# Output important values
terraform output
```

#### 2. Kubernetes Configuration

```bash
# Update kubeconfig
aws eks update-kubeconfig --region us-east-1 --name mcccp-staging

# Verify connection
kubectl cluster-info

# Create namespaces
kubectl apply -f - << 'EOF'
apiVersion: v1
kind: Namespace
metadata:
  name: staging
---
apiVersion: v1
kind: Namespace
metadata:
  name: staging-monitoring
EOF

# Apply base configurations
kubectl apply -k infrastructure/deployment/kubernetes-manifests/overlays/staging/
```

#### 3. Database Setup

```bash
# Get RDS endpoint
DB_ENDPOINT=$(terraform output -raw rds_endpoint)

# Connect and create schema
psql -h ${DB_ENDPOINT} -U postgres -c "CREATE DATABASE mcccp_staging;"
psql -h ${DB_ENDPOINT} -U postgres -d mcccp_staging -c "CREATE USER mcccp WITH PASSWORD 'secure_password';"
psql -h ${DB_ENDPOINT} -U postgres -d mcccp_staging -c "GRANT ALL PRIVILEGES ON DATABASE mcccp_staging TO mcccp;"

# Run migrations
export DATABASE_URL="postgresql://mcccp:secure_password@${DB_ENDPOINT}/mcccp_staging"
alembic upgrade head

# Load anonymized production data (if available)
./scripts/load-anonymized-data.sh staging
```

#### 4. Secret Management

```bash
# Create Kubernetes secrets
kubectl create secret generic app-secrets -n staging \
  --from-literal=database-url="postgresql://mcccp:secure_password@${DB_ENDPOINT}/mcccp_staging" \
  --from-literal=redis-url="redis://mcccp-staging.xxx.cache.amazonaws.com:6379" \
  --from-literal=jwt-secret="staging-jwt-secret-$(openssl rand -hex 32)" \
  --from-literal=mpesa-consumer-key="${MPESA_STAGING_KEY}" \
  --from-literal=mpesa-consumer-secret="${MPESA_STAGING_SECRET}" \
  --dry-run=client -o yaml | kubectl apply -f -
```

#### 5. Application Deployment

```bash
# Deploy all services
kubectl apply -k infrastructure/deployment/kubernetes-manifests/overlays/staging/

# Verify deployments
kubectl get deployments -n staging
kubectl get pods -n staging

# Check logs
kubectl logs -f deployment/auth-service -n staging
```

### Staging URLs

| Service | URL |
|---------|-----|
| API Gateway | https://api-staging.mcccp.io |
| Landing Site | https://staging.mcccp.io |
| Grafana | https://monitoring-staging.mcccp.io |
| Kibana | https://logs-staging.mcccp.io |

---

## Production Environment

### Infrastructure Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        AWS Account: Production                               │
├─────────────────────────────────────────────────────────────────────────────┤
│  VPC: 10.0.0.0/16 (Multi-AZ)                                                │
│  ┌──────────────────────────────────────────────────────────────────────┐  │
│  │  EKS Cluster (production)                                            │  │
│  │  ┌────────────────┐ ┌────────────────┐ ┌────────────────┐           │  │
│  │  │  API Pods      │ │ Worker Pods    │ │ Web Pods       │           │  │
│  │  │  (3-20)        │ │ (2-10)         │ │ (3)            │           │  │
│  │  │  Blue/Green    │ │ Auto-scaled    │ │ CDN-backed     │           │  │
│  │  └────────────────┘ └────────────────┘ └────────────────┘           │  │
│  └──────────────────────────────────────────────────────────────────────┘  │
│  ┌────────────────┐  ┌────────────────┐  ┌─────────────────────────────┐  │
│  │  RDS Primary   │  │ ElastiCache    │  │  S3 Buckets                 │  │
│  │  PostgreSQL    │  │  Redis Cluster │  │  - Content (replicated)     │  │
│  │  (db.r5.xlarge)│  │  (3 nodes)     │  │  - Assets                   │  │
│  │  + 2 Replicas  │  │                │  │  - Backups                  │  │
│  └────────────────┘  └────────────────┘  └─────────────────────────────┘  │
│  ┌──────────────────────────────────────────────────────────────────────┐  │
│  │  CloudFront CDN                                                      │  │
│  │  - Global edge locations                                             │  │
│  │  - Signed URLs for premium content                                   │  │
│  └──────────────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

### High Availability Configuration

```yaml
# Production-specific settings
replicas:
  api:
    min: 3
    max: 20
    targetCPU: 70
  workers:
    min: 2
    max: 10
    targetCPU: 80

resources:
  api:
    requests:
      memory: "512Mi"
      cpu: "250m"
    limits:
      memory: "2Gi"
      cpu: "1000m"
  
database:
  instance_class: db.r5.xlarge
  multi_az: true
  backup_retention: 30
  
cache:
  node_type: cache.r5.large
  num_cache_nodes: 3
  automatic_failover: true
```

### Setup Instructions

#### 1. Infrastructure Provisioning

```bash
cd infrastructure/deployment/terraform

# Initialize Terraform (separate backend for production)
terraform init \
  -backend-config="bucket=mcccp-terraform-state-prod" \
  -backend-config="key=production/terraform.tfstate" \
  -backend-config="region=us-east-1"

# Select production workspace
terraform workspace select production || terraform workspace new production

# Plan with approval requirement
terraform plan -var-file=environments/production.tfvars -out=tfplan

# Apply (requires manual approval)
terraform apply tfplan
```

#### 2. Disaster Recovery Setup

```bash
# Enable cross-region replication for S3
aws s3api put-bucket-replication \
  --bucket mcccp-content-prod \
  --replication-configuration file://replication-config.json

# Configure RDS read replica in secondary region
aws rds create-db-instance-read-replica \
  --db-instance-identifier mcccp-postgresql-replica \
  --source-db-instance-identifier mcccp-postgresql \
  --region us-west-2

# Set up Route53 health checks and failover
aws route53 create-health-check \
  --caller-reference $(date +%s) \
  --health-check-config file://health-check-config.json
```

#### 3. Security Hardening

```bash
# Enable AWS WAF
aws wafv2 create-web-acl \
  --name mcccp-prod-waf \
  --scope REGIONAL \
  --rules file://waf-rules.json

# Configure security groups
aws ec2 create-security-group \
  --group-name mcccp-prod-api \
  --description "Production API security group" \
  --vpc-id ${VPC_ID}

# Enable AWS Shield Advanced
aws shield create-protection \
  --name mcccp-prod-shield \
  --resource-arn ${LOAD_BALANCER_ARN}

# Set up AWS GuardDuty
aws guardduty create-detector --enable
```

#### 4. Monitoring and Alerting

```bash
# Deploy Prometheus and Grafana
kubectl apply -f infrastructure/monitoring/prometheus/
kubectl apply -f infrastructure/monitoring/grafana/

# Configure alerts
kubectl create configmap alertmanager-config \
  --from-file=alertmanager.yml=infrastructure/monitoring/alertmanager.yml \
  -n monitoring --dry-run=client -o yaml | kubectl apply -f -

# Set up PagerDuty integration
kubectl create secret generic pagerduty-key \
  --from-literal=key=${PAGERDUTY_INTEGRATION_KEY} \
  -n monitoring
```

#### 5. Backup Configuration

```bash
# Automated database backups
aws rds modify-db-instance \
  --db-instance-identifier mcccp-postgresql \
  --backup-retention-period 30 \
  --preferred-backup-window 03:00-04:00

# Cross-region backup copy
aws events put-rule \
  --name mcccp-backup-copy \
  --schedule-expression "rate(1 day)"

# Object storage versioning and lifecycle
aws s3api put-bucket-versioning \
  --bucket mcccp-content-prod \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-lifecycle-configuration \
  --bucket mcccp-content-prod \
  --lifecycle-configuration file://lifecycle-prod.json
```

### Production URLs

| Service | URL | Purpose |
|---------|-----|---------|
| API | https://api.mcccp.io | Primary API endpoint |
| Landing | https://mcccp.io | Marketing site |
| CDN | https://cdn.mcccp.io | Content delivery |
| Status | https://status.mcccp.io | Status page |
| Grafana | https://monitoring.mcccp.io | Metrics dashboards |
| Kibana | https://logs.mcccp.io | Log aggregation |

---

## Infrastructure Requirements

### Compute Requirements

| Component | Dev | Staging | Production |
|-----------|-----|---------|------------|
| Kubernetes Nodes | 1 (local) | 3 (t3.medium) | 5+ (m5.large) |
| API Pods | 1 | 2-5 | 3-20 |
| Worker Pods | 1 | 1-3 | 2-10 |
| CPU per Pod | 0.5 | 0.5 | 0.25-1 |
| Memory per Pod | 512MB | 1GB | 512MB-2GB |

### Storage Requirements

| Component | Dev | Staging | Production |
|-----------|-----|---------|------------|
| PostgreSQL | 10GB | 100GB | 1TB+ |
| Object Storage | 50GB | 500GB | 10TB+ |
| Redis | 1GB | 5GB | 20GB |
| Backups | N/A | 300GB | 3TB |

### Network Requirements

| Resource | Requirement |
|----------|-------------|
| Public IPs | ALB, NAT Gateway |
| Private Subnets | EKS nodes, RDS, ElastiCache |
| VPC CIDR | /16 per environment |
| NAT Gateway | 1 per AZ |

### Estimated Costs (Monthly)

| Environment | Compute | Storage | Network | Total (USD) |
|-------------|---------|---------|---------|-------------|
| Development | $0 (local) | $0 | $0 | ~$0 |
| Staging | ~$500 | ~$200 | ~$100 | ~$800 |
| Production | ~$3,000 | ~$1,000 | ~$500 | ~$4,500+ |

---

## Configuration Management

### Configuration Hierarchy

```
configs/
├── base/                      # Default configurations
│   ├── api-config.yml
│   ├── database-config.yml
│   └── logging-config.yml
├── environments/
│   ├── development.yml
│   ├── staging.yml
│   └── production.yml
└── secrets/                   # Encrypted secrets (SOPS)
    ├── development.enc.yml
    ├── staging.enc.yml
    └── production.enc.yml
```

### Environment Variables

#### Required Variables

```bash
# Application
APP_ENV=production
APP_NAME=MCCCP
DEBUG=false
LOG_LEVEL=info

# Database
DATABASE_URL=postgresql://user:pass@host:5432/dbname
DATABASE_POOL_SIZE=20
DATABASE_MAX_OVERFLOW=10

# Redis
REDIS_URL=redis://host:6379/0
REDIS_POOL_SIZE=50

# Object Storage
STORAGE_ENDPOINT=s3.amazonaws.com
STORAGE_ACCESS_KEY=AKIA...
STORAGE_SECRET_KEY=...
STORAGE_BUCKET=mcccp-content
STORAGE_REGION=us-east-1
STORAGE_USE_SSL=true

# JWT
JWT_SECRET=random-secret-key
JWT_ALGORITHM=HS256
JWT_ACCESS_TOKEN_EXPIRE_MINUTES=30
JWT_REFRESH_TOKEN_EXPIRE_DAYS=7

# MPesa
MPESA_ENVIRONMENT=production
MPESA_SHORTCODE=123456
MPESA_PASSKEY=encrypted_passkey
MPESA_CONSUMER_KEY=...
MPESA_CONSUMER_SECRET=...

# Email
SMTP_HOST=smtp.sendgrid.net
SMTP_PORT=587
SMTP_USER=apikey
SMTP_PASSWORD=...

# Monitoring
SENTRY_DSN=https://...@sentry.io/...
DATADOG_API_KEY=...
PROMETHEUS_ENABLED=true
```

### Secret Management with SOPS

```bash
# Install SOPS
brew install sops  # macOS
# or
wget https://github.com/mozilla/sops/releases/download/v3.8.1/sops-v3.8.1.linux -O /usr/local/bin/sops

# Encrypt secrets file
sops --encrypt --in-place configs/secrets/production.yml

# Edit encrypted file
sops configs/secrets/production.yml

# Decrypt for use
sops --decrypt configs/secrets/production.yml > /tmp/secrets.yml
```

### Configuration Validation

```bash
# Validate configuration
python scripts/validate-config.py --env production

# Check for required variables
python scripts/check-env.py --env production
```

---

## Local Development Setup

### Quick Start Script

```bash
#!/bin/bash
# setup-local.sh - One-command local setup

set -e

echo "🚀 Setting up MCCCP Development Environment"

# Check prerequisites
echo "Checking prerequisites..."
command -v docker >/dev/null 2>&1 || { echo "Docker required but not installed. Aborting." >&2; exit 1; }
command -v docker-compose >/dev/null 2>&1 || { echo "Docker Compose required but not installed. Aborting." >&2; exit 1; }
command -v git >/dev/null 2>&1 || { echo "Git required but not installed. Aborting." >&2; exit 1; }

# Clone if needed
if [ ! -d "platform" ]; then
  echo "Cloning repository..."
  git clone https://github.com/mcccp/platform.git
fi

cd platform

# Start infrastructure
echo "Starting infrastructure services..."
docker-compose -f infrastructure/deployment/docker-compose.yml up -d

# Wait for services
echo "Waiting for services to be ready..."
sleep 10

# Check PostgreSQL
until docker-compose exec -T postgres pg_isready -U mcccp; do
  echo "Waiting for PostgreSQL..."
  sleep 2
done

# Check MinIO
curl -sf http://localhost:9000/minio/health/live || echo "MinIO not ready yet"

# Initialize database
echo "Initializing database..."
cd infrastructure/deployment/migration-scripts
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
alembic upgrade head

# Create MinIO buckets
echo "Creating MinIO buckets..."
mc alias set local http://localhost:9000 minioadmin minioadmin
mc mb local/mcccp-dev || true
mc mb local/mcccp-dev-assets || true

echo ""
echo "✅ Setup complete!"
echo ""
echo "Next steps:"
echo "1. Copy .env.example to .env and configure"
echo "2. Start backend services (see README.md)"
echo "3. Start landing site: cd landing-site && npm run dev"
echo ""
echo "Services:"
echo "  - PostgreSQL: localhost:5432"
echo "  - Redis: localhost:6379"
echo "  - MinIO: http://localhost:9001"
echo "  - Mailhog: http://localhost:8025"
```

### IDE Configuration

#### VS Code Setup

Create `.vscode/settings.json`:

```json
{
  "python.defaultInterpreterPath": "./services/auth/venv/bin/python",
  "python.analysis.extraPaths": ["./services/auth/src"],
  "eslint.workingDirectories": ["./landing-site"],
  "typescript.preferences.importModuleSpecifier": "relative",
  "files.exclude": {
    "**/.git": true,
    "**/__pycache__": true,
    "**/*.pyc": true
  }
}
```

Create `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Auth Service",
      "type": "python",
      "request": "launch",
      "module": "uvicorn",
      "args": ["main:app", "--reload", "--port", "8001"],
      "cwd": "${workspaceFolder}/services/auth",
      "console": "integratedTerminal"
    },
    {
      "name": "Landing Site",
      "type": "node",
      "request": "launch",
      "cwd": "${workspaceFolder}/landing-site",
      "runtimeExecutable": "npm",
      "runtimeArgs": ["run", "dev"]
    }
  ]
}
```

---

## Environment Validation

### Health Check Script

```bash
#!/bin/bash
# validate-environment.sh

set -e

ENVIRONMENT="${1:-development}"

echo "=== Validating ${ENVIRONMENT} Environment ==="

# Check Docker
echo "Checking Docker..."
docker info > /dev/null 2>&1 || { echo "❌ Docker not running"; exit 1; }
echo "✅ Docker is running"

# Check services
echo "Checking infrastructure services..."
if [ "$ENVIRONMENT" = "development" ]; then
  docker-compose -f infrastructure/deployment/docker-compose.yml ps | grep -q "Up" || { echo "❌ Services not running"; exit 1; }
  echo "✅ Infrastructure services running"
fi

# Check database
echo "Checking database connectivity..."
if [ "$ENVIRONMENT" = "development" ]; then
  docker-compose exec -T postgres pg_isready -U mcccp > /dev/null 2>&1 || { echo "❌ PostgreSQL not ready"; exit 1; }
else
  pg_isready -d ${DATABASE_URL} > /dev/null 2>&1 || { echo "❌ PostgreSQL not ready"; exit 1; }
fi
echo "✅ Database connection successful"

# Check Redis
echo "Checking Redis..."
if [ "$ENVIRONMENT" = "development" ]; then
  docker-compose exec -T redis redis-cli ping | grep -q "PONG" || { echo "❌ Redis not ready"; exit 1; }
else
  redis-cli -u ${REDIS_URL} ping | grep -q "PONG" || { echo "❌ Redis not ready"; exit 1; }
fi
echo "✅ Redis connection successful"

# Check storage
echo "Checking object storage..."
if [ "$ENVIRONMENT" = "development" ]; then
  curl -sf http://localhost:9000/minio/health/live > /dev/null 2>&1 || { echo "❌ MinIO not ready"; exit 1; }
else
  aws s3 ls ${STORAGE_BUCKET} > /dev/null 2>&1 || { echo "❌ S3 bucket not accessible"; exit 1; }
fi
echo "✅ Object storage accessible"

# Check API health (if running)
echo "Checking API services..."
if curl -sf http://localhost:8001/health > /dev/null 2>&1; then
  echo "✅ Auth service is healthy"
else
  echo "⚠️  Auth service not responding (may not be started)"
fi

echo ""
echo "=== Environment validation complete ==="
```

---

## Appendix

### A. Troubleshooting

#### Common Issues

**PostgreSQL connection refused:**
```bash
# Check if container is running
docker-compose ps

# Check logs
docker-compose logs postgres

# Reset database (WARNING: data loss)
docker-compose down -v
docker-compose up -d
```

**MinIO access denied:**
```bash
# Reset MinIO
docker-compose down -v
docker-compose up -d
mc alias set local http://localhost:9000 minioadmin minioadmin
mc mb local/mcccp-dev
```

**Port already in use:**
```bash
# Find and kill process
lsof -ti:8001 | xargs kill -9
# or use different port
uvicorn main:app --port 8002
```

### B. Useful Commands

```bash
# Reset development environment
docker-compose down -v
rm -rf services/*/venv
rm -rf landing-site/node_modules
./setup-local.sh

# View all logs
docker-compose logs -f

# Access PostgreSQL
docker-compose exec postgres psql -U mcccp -d mcccp_dev

# Access Redis
docker-compose exec redis redis-cli

# Backup local database
docker-compose exec postgres pg_dump -U mcccp mcccp_dev > backup.sql
```

---

*End of Document*
