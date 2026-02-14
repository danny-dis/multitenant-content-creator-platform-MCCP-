# System Architecture Documentation

## Multi-Tenant Android Creator Platform

### Document Version: 1.0
### Last Updated: 2026-02-14

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Architecture Principles](#architecture-principles)
3. [System Overview](#system-overview)
4. [Component Architecture](#component-architecture)
5. [Technology Stack](#technology-stack)
6. [Multi-Tenancy Architecture](#multi-tenancy-architecture)
7. [Data Architecture](#data-architecture)
8. [Security Architecture](#security-architecture)
9. [Integration Patterns](#integration-patterns)
10. [Scalability & Performance](#scalability--performance)
11. [Deployment Architecture](#deployment-architecture)

---

## Executive Summary

This document describes the architecture for a multi-tenant Android creator platform that serves multiple content creators through a single master Android application. The platform enables creators to distribute branded content (audio, video, images, PDFs, and binary files) to their audiences while maintaining complete data isolation between tenants.

### Key Characteristics

- **Single APK, Multiple Tenants**: One Android app serves unlimited creators
- **Runtime Branding**: Dynamic theming per creator without app updates
- **Content Distribution**: Support for files up to 2GB per asset
- **Payment Integration**: MPesa (Kenya) with STK Push, Till, and Paybill
- **Flexible Distribution**: Sideload-ready with Google Play migration path
- **Multi-Modal Auth**: Phone OTP, Email/Password, Google OAuth

---

## Architecture Principles

| Principle | Description |
|-----------|-------------|
| **Multi-Tenancy First** | All components designed with tenant isolation as core requirement |
| **Single Source of Truth** | PostgreSQL with row-level security for data consistency |
| **Event-Driven** | Async processing for uploads, payments, and notifications |
| **Cloud-Native** | Containerized services with horizontal scaling capability |
| **Security by Design** | Defense in depth with encryption at rest and in transit |
| **Progressive Enhancement** | Core features work offline; enhanced with connectivity |

---

## System Overview

### High-Level Components

```
┌─────────────────────────────────────────────────────────────────┐
│                         CLIENT LAYER                             │
├─────────────────┬─────────────────┬─────────────────────────────┤
│  Android App    │  Landing Site   │      Admin Dashboard        │
│  (Single APK)   │   (Next.js)     │      (Internal Tool)        │
└─────────────────┴─────────────────┴─────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                       API GATEWAY LAYER                          │
│              (Kong / AWS API Gateway / Nginx)                    │
│         Rate Limiting • Auth • SSL Termination • Routing         │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                     APPLICATION LAYER                            │
├─────────────────┬─────────────────┬─────────────────────────────┤
│  Auth Service   │ Content Service │    Payment Service          │
│  (FastAPI)      │   (FastAPI)     │     (Node.js)               │
├─────────────────┼─────────────────┼─────────────────────────────┤
│ Tenant Service  │ Analytics Svc   │    Notification Service     │
│   (FastAPI)     │   (FastAPI)     │      (Node.js)              │
└─────────────────┴─────────────────┴─────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                      DATA LAYER                                  │
├─────────────────┬─────────────────┬─────────────────────────────┤
│   PostgreSQL    │     Redis       │    Object Storage           │
│  (Primary DB)   │  (Cache/Queue)  │   (MinIO/S3)                │
├─────────────────┼─────────────────┼─────────────────────────────┤
│  Elasticsearch  │   RabbitMQ      │         CDN                   │
│    (Search)     │ (Message Queue) │   (CloudFront/Cloudflare)   │
└─────────────────┴─────────────────┴─────────────────────────────┘
```

### Component Interactions

1. **Client requests** are routed through API Gateway with tenant context
2. **Authentication** establishes user identity and tenant association
3. **Services** validate tenant context via middleware
4. **Database queries** use Row-Level Security (RLS) for isolation
5. **Async operations** use message queues for reliability
6. **Content delivery** uses CDN for optimal performance

---

## Component Architecture

### 1. Mobile Application (Android)

**Technology**: Native Android (Kotlin) or React Native

**Responsibilities**:
- Runtime tenant configuration loading
- Dynamic theming and branding
- Content streaming and offline caching
- Authentication flows
- Payment initiation (MPesa STK Push)

**Key Modules**:
```
app/
├── presentation/          # UI Layer
│   ├── screens/
│   ├── components/
│   └── theme/
├── domain/               # Business Logic
│   ├── models/
│   ├── repositories/
│   └── usecases/
├── data/                 # Data Layer
│   ├── api/
│   ├── database/
│   └── datastore/
├── di/                   # Dependency Injection
└── utils/                # Utilities
```

**Tenant Resolution Strategy**:
- App launched with tenant identifier (deep link, QR code, or manual entry)
- Tenant config cached locally with TTL
- Background sync for config updates
- Fallback to last known config if offline

### 2. Landing Site

**Technology**: Next.js 14 (App Router) + Tailwind CSS

**Responsibilities**:
- Creator discovery and search
- Onboarding wizard
- Terms & Conditions display
- Payment plan selection
- App download links

**Routes**:
```
/                           # Home - Creator search
/creators                   # Browse creators
/creator/[slug]             # Creator profile
/onboarding                 # Creator signup
/terms                      # Terms & Conditions
/privacy                    # Privacy Policy
/download                   # App download
```

### 3. API Services

#### 3.1 Authentication Service (FastAPI)
**Purpose**: User identity and session management

**Endpoints**:
- `POST /auth/phone/send-otp` - Initiate phone verification
- `POST /auth/phone/verify` - Verify OTP and login
- `POST /auth/email/login` - Email/password login
- `POST /auth/oauth/google` - Google OAuth callback
- `POST /auth/refresh` - Token refresh
- `POST /auth/logout` - Session termination

**JWT Structure**:
```json
{
  "sub": "user_uuid",
  "tenant_id": "tenant_uuid",
  "roles": ["creator", "subscriber"],
  "iat": 1707830400,
  "exp": 1707916800
}
```

#### 3.2 Content Service (FastAPI)
**Purpose**: Content management and delivery

**Endpoints**:
- `GET /content` - List content (with filters)
- `GET /content/:id` - Get content metadata
- `POST /content` - Upload new content (creator only)
- `PUT /content/:id` - Update content
- `DELETE /content/:id` - Remove content
- `GET /content/:id/stream` - Streaming endpoint
- `GET /content/:id/download` - Direct download

**Upload Flow**:
1. Client requests pre-signed URL
2. Service validates quota and permissions
3. Client uploads directly to object storage
4. Webhook confirms upload completion
5. Processing queue generates thumbnails/previews

#### 3.3 Payment Service (Node.js/Express)
**Purpose**: Payment processing and subscription management

**Responsibilities**:
- MPesa STK Push integration
- Till and Paybill number management
- Subscription lifecycle
- Transaction logging
- Webhook handling

**Integration Pattern**:
```
Client → Payment Service → MPesa API
              ↓
        Transaction Record (DB)
              ↓
        Webhook Confirmation
              ↓
        Update Subscription Status
```

#### 3.4 Tenant Service (FastAPI)
**Purpose**: Tenant configuration and management

**Responsibilities**:
- Tenant CRUD operations
- Branding configuration
- Feature flags per tenant
- Quota management
- Domain/subdomain mapping

### 4. Data Storage

#### 4.1 PostgreSQL (Primary Database)
**Rationale**: ACID compliance, JSON support, Row-Level Security

**Key Schemas**:
- `public` - Platform-level data
- `tenant_{uuid}` - Tenant-isolated data (optional)
- Row-Level Security policies on shared tables

**RLS Example**:
```sql
-- Enable RLS on content table
ALTER TABLE content ENABLE ROW LEVEL SECURITY;

-- Policy: Users can only see content from their tenant
CREATE POLICY tenant_isolation ON content
  USING (tenant_id = current_setting('app.current_tenant')::UUID);
```

#### 4.2 Redis
**Purpose**: Session store, cache, rate limiting, pub/sub

**Keyspaces**:
- `session:*` - User sessions
- `tenant:{id}:config` - Tenant configuration cache
- `rate_limit:*` - API rate limiting
- `cache:*` - General purpose cache

#### 4.3 Object Storage (MinIO / S3)
**Purpose**: File storage for content and assets

**Bucket Structure**:
```
content/{tenant_id}/{content_id}/original
content/{tenant_id}/{content_id}/thumbnails/
content/{tenant_id}/{content_id}/previews/
assets/{tenant_id}/branding/logo
assets/{tenant_id}/branding/splash
assets/{tenant_id}/branding/icon
```

**Lifecycle Policy**:
- Original files: Keep indefinitely
- Thumbnails: Auto-generate on upload
- Temp uploads: Expire after 24 hours

### 5. Message Queue (RabbitMQ)
**Purpose**: Async task processing

**Queues**:
- `content.processing` - Video transcoding, thumbnail generation
- `notifications` - Email, SMS, push notifications
- `payments` - Payment reconciliation
- `analytics` - Event processing

### 6. CDN (CloudFront / Cloudflare)
**Purpose**: Content delivery acceleration

**Configuration**:
- Origin: Object Storage (S3/MinIO)
- Cache behaviors by file type
- Signed URLs for premium content
- Edge location optimization

---

## Multi-Tenancy Architecture

### Tenant Isolation Model: **Shared Database, Schema Separation**

We use a hybrid approach combining row-level security with schema separation for optimal balance of isolation and efficiency.

#### Isolation Levels

| Level | Implementation | Use Case |
|-------|---------------|----------|
| **Strict** | Separate PostgreSQL schemas per tenant | Financial data, user profiles |
| **Logical** | Row-Level Security on shared tables | Content, analytics |
| **Cached** | Redis namespacing | Configuration, sessions |

#### Tenant Context Propagation

```
┌─────────────┐
│  Request    │
└──────┬──────┘
       │ X-Tenant-ID header or subdomain
       ▼
┌─────────────┐
│API Gateway  │ Validates tenant exists
└──────┬──────┘
       │ Adds tenant context to request
       ▼
┌─────────────┐
│  Services   │ All queries include tenant filter
└──────┬──────┘
       │
       ▼
┌─────────────┐
│ PostgreSQL  │ RLS policies enforce isolation
└─────────────┘
```

#### Tenant Configuration Structure

```json
{
  "tenant_id": "uuid",
  "slug": "creator-handle",
  "name": "Creator Name",
  "branding": {
    "colors": {
      "primary": "#FF6B35",
      "secondary": "#004E89",
      "accent": "#1A659E"
    },
    "fonts": {
      "heading": "Poppins",
      "body": "Inter"
    },
    "assets": {
      "logo_url": "https://cdn.example.com/...",
      "splash_url": "https://cdn.example.com/...",
      "icon_url": "https://cdn.example.com/..."
    }
  },
  "features": {
    "payments_enabled": true,
    "subscriptions_enabled": true,
    "comments_enabled": false,
    "downloads_enabled": true
  },
  "limits": {
    "max_storage_gb": 100,
    "max_content_items": 1000,
    "max_file_size_bytes": 2147483648
  },
  "mpesa_config": {
    "shortcode": "123456",
    "passkey": "encrypted",
    "till_number": "123456"
  }
}
```

---

## Data Architecture

### Entity Relationship Diagram (Simplified)

```
┌──────────────┐       ┌──────────────┐       ┌──────────────┐
│   tenants    │───┐   │    users     │       │   content    │
├──────────────┤   │   ├──────────────┤       ├──────────────┤
│ id (PK)      │   └──▶│ id (PK)      │   ┌──▶│ id (PK)      │
│ slug         │       │ tenant_id(FK)│   │   │ tenant_id(FK)│
│ name         │       │ phone        │   │   │ creator_id   │
│ config_json  │       │ email        │   │   │ type         │
│ created_at   │       │ auth_provider│   │   │ status       │
└──────────────┘       └──────────────┘   │   │ metadata     │
                                          │   └──────────────┘
┌──────────────┐       ┌──────────────┐   │          │
│subscriptions │◀──────│ transactions │◀──┘          │
├──────────────┤       ├──────────────┤              │
│ id (PK)      │       │ id (PK)      │              │
│ user_id (FK) │       │ user_id (FK) │              │
│ plan_id (FK) │       │ content_id   │              │
│ status       │       │ amount       │              │
│ expires_at   │       │ mpesa_ref    │              │
└──────────────┘       └──────────────┘              │
                                                     ▼
                                              ┌──────────────┐
                                              │content_files │
                                              ├──────────────┤
                                              │ id (PK)      │
                                              │ content_id   │
                                              │ storage_key  │
                                              │ size_bytes   │
                                              │ mime_type    │
                                              └──────────────┘
```

### Data Partitioning Strategy

**Horizontal Partitioning**:
- Content table partitioned by `tenant_id` and `created_at`
- Improves query performance and enables efficient archival

**Sharding Consideration**:
- Current design: Single database instance
- Future scaling: Shard by tenant_id hash when approaching 10k+ tenants

### Backup Strategy

| Type | Frequency | Retention | Method |
|------|-----------|-----------|--------|
| Full DB | Daily | 30 days | pg_dump to S3 |
| Incremental | Hourly | 7 days | WAL archiving |
| Object Storage | Continuous | Cross-region | S3 replication |
| Point-in-time | Continuous | 7 days | RDS PITR |

---

## Security Architecture

### Authentication & Authorization

```
┌────────────────────────────────────────────────────────────────┐
│                     AUTHENTICATION FLOW                         │
└────────────────────────────────────────────────────────────────┘

Phone OTP:
  User enters phone → SMS OTP via Twilio/AfricasTalking
       ↓
  Verify OTP → Issue JWT (access + refresh tokens)

Email/Password:
  Credentials → bcrypt verification → JWT issuance

Google OAuth:
  OAuth flow → Verify ID token → Create/link account → JWT
```

### Authorization Model: RBAC + Tenant Context

**Roles**:
- `platform_admin` - Full system access
- `tenant_admin` - Creator-level admin
- `creator` - Content creator
- `subscriber` - Paid subscriber
- `user` - Registered user

**Permission Matrix**:

| Action | Platform Admin | Tenant Admin | Creator | Subscriber | User |
|--------|---------------|--------------|---------|------------|------|
| Manage tenants | ✓ | ✗ | ✗ | ✗ | ✗ |
| Manage users (own tenant) | ✓ | ✓ | ✗ | ✗ | ✗ |
| Create content | ✓ | ✓ | ✓ | ✗ | ✗ |
| View public content | ✓ | ✓ | ✓ | ✓ | ✓ |
| View premium content | ✓ | ✓ | ✓ | ✓ | ✗ |
| Download content | ✓ | ✓ | ✓ | ✓* | ✗ |

*If enabled by creator

### Data Protection

**Encryption at Rest**:
- PostgreSQL: AWS RDS encryption / self-managed LUKS
- Object Storage: Server-side encryption (SSE-S3 or SSE-KMS)
- Redis: Encrypted snapshots

**Encryption in Transit**:
- TLS 1.3 for all API communications
- Certificate pinning in mobile app
- mTLS for service-to-service communication

**Secrets Management**:
- HashiCorp Vault or AWS Secrets Manager
- Automatic rotation for database credentials
- Encrypted environment variables

### API Security

| Layer | Implementation |
|-------|---------------|
| Rate Limiting | Redis-based per-tenant and per-user |
| Input Validation | Pydantic schemas, strict type checking |
| SQL Injection | Parameterized queries, ORM-only |
| XSS Prevention | Output encoding, CSP headers |
| CSRF Protection | Token validation for state-changing ops |

---

## Integration Patterns

### 1. MPesa Integration

**STK Push Flow**:
```
User initiates payment
        ↓
App → POST /payments/stk-push
        ↓
Payment Service generates timestamp + password hash
        ↓
POST to Safaricom API
        ↓
Store pending transaction (DB)
        ↓
User receives STK prompt on phone
        ↓
User enters PIN
        ↓
Safaricom → Webhook confirmation
        ↓
Update transaction status
        ↓
Notify user (push notification)
```

**Error Handling**:
- Timeout: Retry with exponential backoff (max 3)
- Failed: Log reason, notify user, offer retry
- Duplicate: Idempotency key prevention

### 2. Content Upload Pattern

**Direct-to-Storage Upload**:
```
Client requests upload URL
        ↓
Content Service validates permissions
        ↓
Generate pre-signed URL (15 min expiry)
        ↓
Client uploads directly to Object Storage
        ↓
Storage triggers webhook on completion
        ↓
Content Service updates record status
        ↓
Queue processing job (transcoding, thumbnails)
```

### 3. Real-time Updates

**WebSocket Architecture**:
```
Client connects with JWT
        ↓
Connection Manager assigns to tenant room
        ↓
Broadcast events:
  - New content published
  - Payment confirmation
  - Comments/reactions
```

**Fallback**: Server-Sent Events (SSE) for restricted environments

---

## Scalability & Performance

### Horizontal Scaling Strategy

```
                    ┌─────────────────┐
                    │   Load Balancer │
                    │    (ALB/NLB)    │
                    └────────┬────────┘
                             │
              ┌──────────────┼──────────────┐
              │              │              │
              ▼              ▼              ▼
        ┌─────────┐    ┌─────────┐    ┌─────────┐
        │ API Pod │    │ API Pod │    │ API Pod │
        │   #1    │    │   #2    │    │   #N    │
        └────┬────┘    └────┬────┘    └────┬────┘
             │              │              │
             └──────────────┼──────────────┘
                            │
                    ┌───────┴───────┐
                    │   PostgreSQL   │
                    │   (Primary)    │
                    └───────┬───────┘
                            │
                    ┌───────┴───────┐
                    │   (Read Replicas)│
                    └───────────────┘
```

### Performance Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| API Response Time | < 200ms p95 | Caching, query optimization |
| Content Download | > 10 Mbps | CDN edge distribution |
| Video Start Time | < 3 seconds | Adaptive bitrate, preloading |
| App Launch | < 2 seconds | Config caching, lazy loading |
| Concurrent Users | 10,000+ | Horizontal pod autoscaling |

### Caching Strategy

| Layer | Technology | TTL | Invalidation |
|-------|-----------|-----|--------------|
| API Response | Redis | 5 min | Cache-aside |
| Tenant Config | Redis | 1 hour | Pub/sub on update |
| Static Assets | CDN | 1 day | Versioned URLs |
| Database Query | PostgreSQL | N/A | Materialized views |

---

## Deployment Architecture

### Container Orchestration

**Kubernetes (EKS/GKE/AKS)**:

```yaml
# Example deployment structure
namespaces:
  - production
  - staging
  
services:
  - api-gateway
  - auth-service
  - content-service
  - payment-service
  - tenant-service
  - notification-service
  
workloads:
  - deployment: api-services
    replicas: 3-20 (HPA)
  - deployment: background-workers
    replicas: 2-10 (HPA)
  - statefulset: postgresql
    replicas: 1 (primary) + 2 (read replicas)
  - statefulset: redis
    replicas: 3 (cluster mode)
```

### CI/CD Pipeline

```
Developer pushes code
        ↓
GitHub Actions / GitLab CI
        ↓
┌─────────────────────────┐
│ 1. Lint & Unit Tests    │
│ 2. Security Scanning    │
│ 3. Build Docker images  │
│ 4. Integration Tests    │
└─────────────────────────┘
        ↓
Deploy to Staging
        ↓
Smoke Tests
        ↓
Manual Approval (prod)
        ↓
Deploy to Production
        ↓
Health Checks
        ↓
Traffic Rollout (canary)
```

### Infrastructure as Code

**Terraform Modules**:
- `modules/vpc` - Network infrastructure
- `modules/eks` - Kubernetes cluster
- `modules/rds` - PostgreSQL instances
- `modules/s3` - Object storage buckets
- `modules/cloudfront` - CDN distribution

### Monitoring & Observability

**Metrics**: Prometheus + Grafana
- Request rate, latency, errors (RED method)
- Database connection pool status
- Queue depth and processing rate
- Storage utilization per tenant

**Logging**: ELK Stack or Loki
- Structured JSON logging
- Correlation IDs across services
- Tenant-scoped log filtering

**Tracing**: Jaeger or AWS X-Ray
- Distributed request tracing
- Performance bottleneck identification
- Service dependency mapping

**Alerting**: PagerDuty/Opsgenie
- High error rates
- Database connection exhaustion
- Payment gateway failures
- Storage capacity thresholds

---

## Appendix

### A. Technology Decision Matrix

| Component | Primary Choice | Alternative | Rationale |
|-----------|---------------|-------------|-----------|
| Backend | Python/FastAPI | Node.js/Express | FastAPI offers excellent async support, type safety, and OpenAPI auto-generation |
| Database | PostgreSQL 15 | MySQL 8 | Superior JSON support, RLS, and GIS capabilities |
| Mobile | Kotlin (Native) | React Native | Better performance and native experience for media-heavy app |
| Frontend | Next.js | Nuxt.js | React ecosystem maturity, Vercel deployment ease |
| Storage | MinIO | AWS S3 | Self-hostable initially, S3-compatible API |
| Queue | RabbitMQ | Apache Kafka | Easier operational overhead, sufficient for current scale |
| Cache | Redis | Memcached | Persistence, data structures, pub/sub |
| CDN | Cloudflare | AWS CloudFront | Better pricing, DDoS protection included |

### B. Development Environment Setup

See `docs/development/setup.md` (to be created)

### C. API Documentation

Interactive OpenAPI docs available at `/docs` on each service when running locally.

### D. Troubleshooting Guide

See `docs/operations/troubleshooting.md` (to be created)

---

## Diagrams

Refer to the following Mermaid diagrams in the `diagrams/` directory:

1. `high-level-architecture.mmd` - System-wide component overview
2. `data-flow.mmd` - Request and data flow patterns
3. `multi-tenant-data-isolation.mmd` - Tenant isolation implementation
4. `mobile-app-architecture.mmd` - Android app internal structure
5. `deployment-architecture.mmd` - Production deployment topology

---

*End of Document*
