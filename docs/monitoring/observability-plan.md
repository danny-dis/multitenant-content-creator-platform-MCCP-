# Multi-Tenant Android Creator Platform - Observability Plan

## Executive Summary

This document outlines the comprehensive monitoring and observability strategy for the multi-tenant Android creator platform, enabling proactive detection, rapid incident response, and business intelligence insights.

---

## 1. Observability Pillars

### 1.1 Metrics
Metrics provide quantitative data about system behavior and business performance.

**Types of Metrics:**
- **System Metrics**: CPU, memory, disk I/O, network
- **Application Metrics**: Response times, throughput, error rates
- **Business Metrics**: Revenue, conversion rates, user engagement
- **Custom Metrics**: Tenant-specific KPIs, feature usage

**Collection Strategy:**
- Prometheus for time-series metrics collection
- Grafana for visualization and alerting
- Custom application metrics via Micrometer/Prometheus client libraries
- Mobile analytics via Firebase Analytics

### 1.2 Logs
Logs provide detailed event records for debugging and auditing.

**Log Categories:**
- **Application Logs**: INFO, WARN, ERROR, DEBUG levels
- **Access Logs**: API request/response details
- **Audit Logs**: Security and compliance events
- **Transaction Logs**: MPesa payment records

**Log Aggregation:**
- Loki for log storage and querying
- Promtail for log collection
- Structured logging (JSON format)
- Log correlation via trace IDs

**Retention Policy:**
| Log Type | Retention Period | Storage |
|----------|-----------------|---------|
| Application Logs | 30 days | Loki (hot) |
| Application Logs | 90 days | S3 (cold) |
| Audit Logs | 7 years | S3 + Glacier |
| Transaction Logs | 5 years | S3 + Glacier |
| Debug Logs | 7 days | Loki only |

### 1.3 Traces
Traces provide end-to-end visibility into request flows across services.

**Trace Components:**
- **Spans**: Individual operations
- **Traces**: Complete request flows
- **Baggage**: Context propagation

**Implementation:**
- OpenTelemetry for instrumentation
- Jaeger for trace collection and visualization
- W3C Trace Context for propagation
- Sampling: 100% for errors, 10% for success (adjustable)

---

## 2. Monitoring Architecture

### 2.1 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                               Client Layer                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐ │
│  │ Android App  │  │   Web App    │  │   Admin      │  │   Creator App    │ │
│  │ (Firebase)   │  │  (RUM)       │  │   Portal     │  │   (Flutter)      │ │
│  └──────────────┘  └──────────────┘  └──────────────┘  └──────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                            API Gateway / Load Balancer                       │
│                    (Nginx / AWS ALB - Access Logs)                           │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
           ┌───────────────────────────┼───────────────────────────┐
           │                           │                           │
           ▼                           ▼                           ▼
┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────┐
│   Application       │  │   Application       │  │   Application       │
│   Services          │  │   Services          │  │   Services          │
│   (Kubernetes Pods) │  │   (Kubernetes Pods) │  │   (Kubernetes Pods) │
│                     │  │                     │  │                     │
│  - Auth Service     │  │  - Content Service  │  │  - Payment Service  │
│  - User Service     │  │  - Storage Service  │  │  - MPesa Gateway    │
│  - Tenant Service   │  │  - Creator Service  │  │  - Notification     │
└─────────────────────┘  └─────────────────────┘  └─────────────────────┘
           │                           │                           │
           └───────────────────────────┼───────────────────────────┘
                                       │
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                         Data Layer                                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐    │
│  │  PostgreSQL  │  │    Redis     │  │   MongoDB    │  │    S3        │    │
│  │  (Primary)   │  │   (Cache)    │  │   (Media)    │  │  (Storage)   │    │
│  └──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘    │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                      Observability Stack                                     │
│                                                                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐    │
│  │  Prometheus  │  │    Loki      │  │   Jaeger     │  │   Grafana    │    │
│  │  (Metrics)   │  │   (Logs)     │  │  (Traces)    │  │ (Dashboards) │    │
│  └──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘    │
│         │                 │                 │                 │             │
│         ▼                 ▼                 ▼                 ▼             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐    │
│  │ Alertmanager │  │   Promtail   │  │  OpenTel     │  │  Dashboards  │    │
│  │  (Alerts)    │  │ (Collectors) │  │  Collector   │  │   & Alerts   │    │
│  └──────────────┘  └──────────────┘  └──────────────┘  └──────────────┘    │
│                                                                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                      │
│  │   PagerDuty  │  │    Slack     │  │    Email     │                      │
│  │   (On-Call)  │  │  (Channels)  │  │  (Digests)   │                      │
│  └──────────────┘  └──────────────┘  └──────────────┘                      │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 2.2 Component Details

#### Prometheus
- **Role**: Time-series metrics collection
- **Scrape Interval**: 15s (default), 5s (critical)
- **Retention**: 15 days local, long-term in Thanos/Cortex
- **Storage**: 100GB per instance
- **High Availability**: 2+ replicas with Thanos Sidecar

#### Loki
- **Role**: Log aggregation and storage
- **Ingestion Rate**: 1GB/day (initial), scalable
- **Retention**: See retention policy table above
- **Storage**: S3 backend
- **Query Performance**: Indexed by tenant_id, timestamp, level

#### Jaeger
- **Role**: Distributed tracing
- **Sampling**: Adaptive sampling (head-based)
- **Retention**: 7 days hot, 30 days cold (S3)
- **Storage**: Elasticsearch or Badger
- **Max Trace Size**: 10MB per trace

#### Grafana
- **Role**: Visualization and alerting
- **Version**: Latest stable
- **Authentication**: SSO via Auth0/Keycloak
- **Dashboards**: Organized by team/function
- **Annotations**: Deployment markers, incidents

---

## 3. Service Level Indicators (SLIs) and Objectives (SLOs)

### 3.1 System SLIs/SLOs

| Service | SLI | SLO | Measurement Window |
|---------|-----|-----|-------------------|
| API Gateway | Availability | 99.9% | Rolling 30 days |
| API Gateway | Latency (p99) | <500ms | Rolling 30 days |
| API Gateway | Error Rate | <0.1% | Rolling 30 days |
| Auth Service | Availability | 99.95% | Rolling 30 days |
| Auth Service | Latency (p99) | <200ms | Rolling 30 days |
| Database | Availability | 99.99% | Rolling 30 days |
| Database | Query Latency (p99) | <100ms | Rolling 30 days |
| Storage Service | Upload Success Rate | 99.9% | Rolling 30 days |
| Storage Service | Download Latency (p95) | <2s | Rolling 30 days |

### 3.2 Business SLIs/SLOs

| Metric | Target | Measurement |
|--------|--------|-------------|
| MPesa Success Rate | >98% | Per transaction type |
| Purchase Conversion | >3% | Per tenant avg |
| App Crash Rate | <1% | Per version |
| Monthly Active Users | Growth >10% | MoM |
| Creator Upload Success | >99.5% | Per tenant |
| User Session Duration | >5 min avg | Per tenant |

### 3.3 Error Budgets

**Calculation:**
- Error Budget = 100% - SLO
- For 99.9% availability: 0.1% error budget
- Monthly budget: 43.2 minutes downtime

**Policy:**
- <50% budget consumed: Normal operations
- 50-75% consumed: Freeze non-critical deployments
- >75% consumed: All deployments frozen, incident review required
- Budget exhausted: Emergency mode, page on-call immediately

---

## 4. Alerting Strategy

### 4.1 Alert Severity Levels

| Severity | Response Time | Notification | Example |
|----------|--------------|--------------|---------|
| **Critical (P1)** | 5 minutes | Page/SMS/Call | Service down, data loss, security breach |
| **Warning (P2)** | 30 minutes | Slack + Email | High error rate, latency degradation |
| **Info (P3)** | 4 hours | Slack | Capacity warnings, anomaly detection |
| **Low (P4)** | Next business day | Email digest | Minor issues, trends |

### 4.2 Alert Routing

```yaml
Routing Logic:
  Critical:
    - PagerDuty (Primary On-Call)
    - PagerDuty (Secondary On-Call - escalation after 10 min)
    - Slack #incidents-critical
    
  Warning:
    - Slack #alerts-warning
    - Email to team leads
    
  Info:
    - Slack #monitoring-info
    
  Business Hours Only:
    - Time-based routing (8 AM - 6 PM EAT)
    - Exclude weekends for non-critical
```

### 4.3 On-Call Rotation

**Structure:**
- **Primary On-Call**: 24/7 rotation, 1 week shifts
- **Secondary On-Call**: Backup, escalates after 10 min
- **Shadow On-Call**: New team members, observe only

**Schedule:**
- 4 engineers per rotation
- Handoff: Monday 9 AM EAT
- Primary: Week 1
- Secondary: Week 2 (overlap for context)
- Escalation Manager: Engineering Manager

**Compensation:**
- Fixed weekly stipend for on-call
- Additional compensation if paged
- Time off in lieu for overnight incidents

**Tools:**
- PagerDuty for scheduling and paging
- Slack for coordination
- Runbooks in wiki

---

## 5. Incident Response

### 5.1 Incident Severity Classification

| Severity | Definition | Response | Communication |
|----------|-----------|----------|---------------|
| **SEV 1** | Complete outage, data loss, security breach | All hands, war room | CEO, stakeholders, customers |
| **SEV 2** | Major functionality impaired | On-call + domain experts | Team leads, affected tenants |
| **SEV 3** | Minor functionality impaired | On-call only | Internal team |
| **SEV 4** | Low impact, cosmetic issues | Backlog | None |

### 5.2 Incident Response Process

```
1. DETECTION (0-5 min)
   └─ Alert fires or manual detection
   └─ Page on-call engineer
   
2. ACKNOWLEDGMENT (5 min)
   └─ Acknowledge alert in PagerDuty
   └─ Assess severity
   └─ Open incident channel
   
3. TRIAGE (5-15 min)
   └─ Gather context from dashboards
   └─ Check recent deployments
   └─ Identify affected tenants/users
   
4. MITIGATION (15-60 min)
   └─ Apply immediate fix or rollback
   └─ Implement temporary workaround
   └─ Monitor for recovery
   
5. RESOLUTION (Ongoing)
   └─ Confirm service restoration
   └─ Monitor for 30 min post-fix
   └─ Close incident
   
6. POST-INCIDENT (24-48 hours)
   └─ Write incident report
   └─ Conduct blameless postmortem
   └─ Create action items
   └─ Share learnings
```

### 5.3 Communication Templates

**Initial Alert (Slack):**
```
🚨 CRITICAL ALERT: Service Degradation
Service: API Gateway
Severity: SEV 2
Impact: Slow response times (>2s) affecting all tenants
On-Call: @engineer-name
Status: Investigating
Thread: #incident-2024-xxx
```

**Status Update (Every 30 min):**
```
📊 Incident Update
Duration: 45 minutes
Current Status: Mitigation in progress
Impact: 25% of requests affected
Action: Rolling back deployment v2.3.1
ETA: 15 minutes
```

**Resolution:**
```
✅ INCIDENT RESOLVED
Duration: 1 hour 23 minutes
Root Cause: Database connection pool exhaustion
Resolution: Increased pool size, restarted service
Follow-up: Postmortem scheduled for tomorrow 10 AM
```

---

## 6. Multi-Tenant Visibility

### 6.1 Tenant Isolation in Monitoring

**Labels/Tags:**
```yaml
All metrics/logs/traces include:
  - tenant_id: unique tenant identifier
  - tenant_tier: free/premium/enterprise
  - tenant_region: ke/ng/tz/ug
  - environment: production/staging/dev
```

### 6.2 Tenant-Specific Dashboards

**Access Control:**
- Tenants can view their own metrics only
- Tenant admins can invite team members
- Platform admins see aggregated data

**Metrics per Tenant:**
- Active users (DAU/MAU)
- API usage and quota
- Storage consumption
- Purchase revenue
- MPesa transaction volume
- Content upload/download metrics
- Error rates specific to tenant

### 6.3 Quota and Limit Monitoring

**Thresholds:**
- 80% of quota: Warning notification
- 95% of quota: Critical alert
- 100% of quota: Hard limit enforcement

**Metrics:**
- API requests per minute
- Storage GB used
- Bandwidth consumed
- Concurrent users
- Premium feature usage

---

## 7. Mobile App Monitoring

### 7.1 Firebase Crashlytics

**Integration:**
```gradle
// Android build.gradle
dependencies {
    implementation 'com.google.firebase:firebase-crashlytics:18.6.0'
    implementation 'com.google.firebase:firebase-analytics:21.5.0'
    implementation 'com.google.firebase:firebase-perf:20.5.1'
}
```

**Tracked Events:**
- App crashes and ANRs
- Non-fatal errors
- Custom keys (tenant_id, user_id, feature)
- Breadcrumbs (user actions leading to crash)

**Alerting:**
- New issue in release: Slack notification
- Crash rate >1%: PagerDuty alert
- ANR rate >0.5%: Warning alert

### 7.2 Performance Monitoring

**Custom Traces:**
- App startup time
- Screen load times
- Network request latency
- Database query performance
- Image loading times

**Network Monitoring:**
- API endpoint latency
- Success/failure rates
- Payload sizes
- Retry patterns

### 7.3 Analytics Events

**Tracked Metrics:**
- Daily/Monthly Active Users
- Session duration
- Screen views
- Feature adoption
- Purchase funnel
- Content engagement

---

## 8. MPesa Transaction Monitoring

### 8.1 Transaction Metrics

**Key Metrics:**
- Transaction volume (KES/minute)
- Success rate by type (STK Push, C2B, B2C)
- Average transaction value
- Failure reasons breakdown
- Callback latency
- Settlement delays

### 8.2 Alerting Thresholds

**Critical Alerts:**
- Success rate <95% for 5 minutes
- No callbacks received for 10 minutes
- Duplicate transaction detected
- Settlement delay >24 hours

**Warning Alerts:**
- Success rate <98% for 15 minutes
- Transaction volume drop >50%
- Average transaction value anomaly

### 8.3 Reconciliation

**Daily Reconciliation:**
- Compare MPesa reports with internal records
- Identify missing callbacks
- Track pending transactions
- Generate discrepancy reports

---

## 9. Dashboard Organization

### 9.1 Grafana Folder Structure

```
📁 Dashboards/
├── 📁 Platform/
│   ├── System Health Overview
│   ├── Infrastructure Resources
│   ├── Kubernetes Cluster
│   └── Network Performance
├── 📁 Services/
│   ├── API Gateway
│   ├── Authentication Service
│   ├── Content Service
│   ├── Payment Service
│   └── Storage Service
├── 📁 Business/
│   ├── Revenue & Purchases
│   ├── User Engagement
│   ├── Tenant Analytics
│   └── MPesa Transactions
├── 📁 Mobile/
│   ├── Crash Analytics
│   ├── Performance Metrics
│   ├── User Sessions
│   └── Feature Adoption
├── 📁 Security/
│   ├── Authentication Events
│   ├── Rate Limiting
│   └── Audit Logs
└── 📁 On-Call/
    ├── Current Incidents
    ├── Alert Summary
    └── SLO Compliance
```

### 9.2 Dashboard Refresh Rates

- **Real-time**: 5 seconds (critical metrics)
- **Standard**: 30 seconds (most dashboards)
- **Business**: 5 minutes (revenue, analytics)
- **Historical**: 1 hour (long-term trends)

---

## 10. Cost Optimization

### 10.1 Storage Costs

**Metrics Retention Strategy:**
- Raw metrics: 15 days (Prometheus)
- Aggregated metrics: 1 year (Thanos/Cortex)
- Long-term trends: 5 years (S3 Parquet)

**Log Sampling:**
- Debug logs: 1% sampling in production
- Error logs: 100% retention
- Access logs: 10% sampling (adjustable)

### 10.2 Query Optimization

- Pre-aggregated metrics for common queries
- Log stream selection by labels
- Time range limits for ad-hoc queries
- Query caching in Grafana

---

## 11. Implementation Roadmap

### Phase 1: Foundation (Weeks 1-2)
- [ ] Deploy Prometheus + Grafana
- [ ] Configure basic system monitoring
- [ ] Set up alerting infrastructure
- [ ] Create system health dashboard

### Phase 2: Application (Weeks 3-4)
- [ ] Instrument application services
- [ ] Deploy Loki for log aggregation
- [ ] Configure application alerts
- [ ] Create service-specific dashboards

### Phase 3: Tracing (Weeks 5-6)
- [ ] Deploy Jaeger
- [ ] Integrate OpenTelemetry
- [ ] Configure distributed tracing
- [ ] Set up trace-based alerts

### Phase 4: Business (Weeks 7-8)
- [ ] Implement business metrics
- [ ] Create business dashboards
- [ ] Set up MPesa monitoring
- [ ] Configure multi-tenant views

### Phase 5: Mobile (Weeks 9-10)
- [ ] Integrate Firebase Crashlytics
- [ ] Configure mobile analytics
- [ ] Create mobile dashboards
- [ ] Set up mobile alerts

### Phase 6: Optimization (Ongoing)
- [ ] Tune alert thresholds
- [ ] Optimize query performance
- [ ] Refine SLOs based on data
- [ ] Automate runbooks

---

## 12. Runbooks

### 12.1 High Error Rate

**Symptoms:** Error rate >1% for 5 minutes

**Steps:**
1. Check recent deployments: `kubectl get pods --sort-by=.metadata.creationTimestamp`
2. Review error logs in Loki: `{app="api-gateway"} |= "ERROR"`
3. Check database performance metrics
4. Identify affected tenants from logs
5. If deployment-related: Initiate rollback
6. If database-related: Check connection pools and slow queries
7. Escalate if unresolved in 15 minutes

### 12.2 Database Connection Issues

**Symptoms:** Connection pool exhaustion, query timeouts

**Steps:**
1. Check current connections: `SELECT count(*) FROM pg_stat_activity;`
2. Identify blocking queries: `SELECT * FROM pg_locks;`
3. Check connection pool metrics in Grafana
4. Restart connection pools if needed
5. Scale database resources if sustained load
6. Review recent code changes for connection leaks

### 12.3 MPesa Callback Failures

**Symptoms:** No callbacks received, pending transactions

**Steps:**
1. Check callback endpoint health
2. Verify SSL certificate validity
3. Review recent firewall changes
4. Check application logs for callback processing errors
5. Manually reconcile pending transactions
6. Contact MPesa support if external issue

---

## 13. Compliance and Security

### 13.1 Audit Requirements

**Data to Retain:**
- All authentication events (7 years)
- MPesa transactions (7 years)
- Administrative actions (7 years)
- Data access logs (3 years)

### 13.2 Access Control

**Grafana:**
- Admin: Full access
- Editor: Dashboard creation, no config
- Viewer: Read-only access
- Tenant: Tenant-specific data only

**Log Access:**
- Application logs: Engineering team
- Audit logs: Security team + compliance
- Transaction logs: Finance + compliance

### 13.3 Data Privacy

- PII redaction in logs (emails, phone numbers)
- Tenant data isolation
- Encrypted storage at rest
- TLS in transit
- Regular access reviews

---

## 14. Appendix

### 14.1 Tool Versions

| Component | Version | Notes |
|-----------|---------|-------|
| Prometheus | v2.48.0 | Latest stable |
| Grafana | v10.2.3 | Enterprise features |
| Loki | v2.9.0 | Distributed mode |
| Jaeger | v1.50.0 | All-in-one for dev |
| Alertmanager | v0.26.0 | HA cluster |
| OpenTelemetry | v1.21.0 | Java SDK |

### 14.2 Resource Requirements

| Component | CPU | Memory | Storage |
|-----------|-----|--------|---------|
| Prometheus | 2 cores | 16 GB | 500 GB SSD |
| Grafana | 1 core | 4 GB | 50 GB |
| Loki | 4 cores | 16 GB | 2 TB (S3 backed) |
| Jaeger | 2 cores | 8 GB | 500 GB |
| Alertmanager | 0.5 core | 1 GB | 10 GB |

### 14.3 Contact Information

| Role | Contact | Escalation |
|------|---------|------------|
| On-Call | PagerDuty rotation | Engineering Manager |
| Platform Team | platform@company.com | VP Engineering |
| Security | security@company.com | CISO |
| MPesa Support | support@safaricom.co.ke | Account Manager |

---

*Document Version: 1.0*
*Last Updated: 2026-02-14*
*Next Review: 2026-05-14*
