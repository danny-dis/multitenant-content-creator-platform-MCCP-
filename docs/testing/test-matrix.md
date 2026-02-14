# Test Matrix for Multi-Tenant Creator Platform

## Feature-Based Test Cases

### 1. Authentication & Authorization

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| AUTH-001 | OTP Login | User receives OTP via SMS | P0 | E2E | Yes |
| AUTH-002 | OTP Login | Valid OTP authenticates user | P0 | E2E | Yes |
| AUTH-003 | OTP Login | Invalid OTP shows error | P0 | Unit | Yes |
| AUTH-004 | OTP Login | OTP expires after 5 minutes | P1 | Integration | Yes |
| AUTH-005 | OTP Login | Resend OTP functionality | P1 | E2E | Yes |
| AUTH-006 | Email Login | Valid credentials login | P0 | E2E | Yes |
| AUTH-007 | Email Login | Invalid password shows error | P0 | Unit | Yes |
| AUTH-008 | Email Login | Account lockout after 5 attempts | P1 | Integration | Yes |
| AUTH-009 | Google Sign-In | Successful OAuth flow | P0 | E2E | Yes |
| AUTH-010 | Google Sign-In | Cancelled flow handling | P1 | E2E | Yes |
| AUTH-011 | Token Refresh | Access token refreshes automatically | P0 | Integration | Yes |
| AUTH-012 | Token Refresh | Logout on refresh token expiry | P1 | Integration | Yes |
| AUTH-013 | Session Management | Session persists across app restarts | P1 | E2E | Yes |
| AUTH-014 | Logout | Clear all session data | P0 | Unit | Yes |
| AUTH-015 | Biometric | Fingerprint/face authentication | P2 | E2E | Yes |

### 2. Multi-Tenant System

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| TENANT-001 | Tenant Isolation | User from tenant A cannot access tenant B data | P0 | Integration | Yes |
| TENANT-002 | Tenant Isolation | API requests include correct tenant header | P0 | Unit | Yes |
| TENANT-003 | Tenant Switching | Switch between accessible tenants | P0 | E2E | Yes |
| TENANT-004 | Tenant Switching | Cache cleared on tenant switch | P1 | Integration | Yes |
| TENANT-005 | Tenant Discovery | Auto-detect tenant from email domain | P1 | Unit | Yes |
| TENANT-006 | Tenant Branding | Load custom theme per tenant | P1 | E2E | Yes |
| TENANT-007 | Tenant Branding | Display tenant logo and colors | P1 | E2E | Yes |
| TENANT-008 | Tenant Config | Respect tenant feature flags | P1 | Integration | Yes |
| TENANT-009 | Tenant Onboarding | New tenant setup flow | P2 | E2E | Yes |
| TENANT-010 | Tenant Billing | Tenant-specific pricing plans | P2 | Integration | Yes |

### 3. Content Management

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| CONTENT-001 | Upload | Upload image with progress | P0 | E2E | Yes |
| CONTENT-002 | Upload | Upload video with compression | P0 | E2E | Yes |
| CONTENT-003 | Upload | Upload audio file | P1 | E2E | Yes |
| CONTENT-004 | Upload | Handle upload failure and retry | P1 | Integration | Yes |
| CONTENT-005 | Upload | Validate file size limits | P1 | Unit | Yes |
| CONTENT-006 | Upload | Validate file type restrictions | P1 | Unit | Yes |
| CONTENT-007 | Download | Download purchased content | P0 | E2E | Yes |
| CONTENT-008 | Download | Offline access to downloaded content | P0 | E2E | Yes |
| CONTENT-009 | Download | Resume interrupted download | P1 | Integration | Yes |
| CONTENT-010 | Streaming | Stream video content | P0 | E2E | Yes |
| CONTENT-011 | Streaming | Adaptive bitrate streaming | P2 | E2E | Yes |
| CONTENT-012 | Organization | Create folders/collections | P2 | E2E | Yes |
| CONTENT-013 | Organization | Sort and filter content | P2 | E2E | Yes |
| CONTENT-014 | Metadata | Edit content title and description | P1 | E2E | Yes |
| CONTENT-015 | Metadata | Add tags and categories | P2 | E2E | Yes |
| CONTENT-016 | Thumbnails | Auto-generate video thumbnails | P2 | Integration | Yes |
| CONTENT-017 | Preview | Show content preview before purchase | P1 | E2E | Yes |
| CONTENT-018 | DRM | Content encryption and protection | P1 | Integration | Yes |

### 4. Purchase Flows

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| PURCHASE-001 | Browse | View content catalog | P0 | E2E | Yes |
| PURCHASE-002 | Browse | Search content by keyword | P0 | E2E | Yes |
| PURCHASE-003 | Browse | Filter by category/price | P1 | E2E | Yes |
| PURCHASE-004 | Product Page | View content details | P0 | E2E | Yes |
| PURCHASE-005 | Product Page | See pricing and creator info | P0 | E2E | Yes |
| PURCHASE-006 | Cart | Add item to cart | P1 | E2E | Yes |
| PURCHASE-007 | Cart | Remove item from cart | P1 | E2E | Yes |
| PURCHASE-008 | Cart | Apply discount code | P2 | Integration | Yes |
| PURCHASE-009 | Checkout | Review order summary | P0 | E2E | Yes |
| PURCHASE-010 | Checkout | Select payment method | P0 | E2E | Yes |
| PURCHASE-011 | Purchase History | View past purchases | P1 | E2E | Yes |
| PURCHASE-012 | Purchase History | Re-download purchased content | P1 | E2E | Yes |
| PURCHASE-013 | Refunds | Request refund within policy | P2 | Integration | Yes |

### 5. MPesa Payment Integration

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| MPESA-001 | STK Push | Initiate payment request | P0 | E2E | Yes |
| MPESA-002 | STK Push | Handle successful payment | P0 | Integration | Yes |
| MPESA-003 | STK Push | Handle cancelled payment | P0 | Integration | Yes |
| MPESA-004 | STK Push | Handle timeout | P1 | Integration | Yes |
| MPESA-005 | STK Push | Retry failed push | P1 | Integration | Yes |
| MPESA-006 | Callback | Process successful callback | P0 | Integration | Yes |
| MPESA-007 | Callback | Verify callback signature | P0 | Unit | Yes |
| MPESA-008 | Callback | Handle duplicate callbacks | P1 | Integration | Yes |
| MPESA-009 | Callback | Handle late callback | P1 | Integration | Yes |
| MPESA-010 | Query | Query transaction status | P1 | Integration | Yes |
| MPESA-011 | Query | Auto-query pending transactions | P1 | Integration | Yes |
| MPESA-012 | Validation | Validate phone number format | P0 | Unit | Yes |
| MPESA-013 | Validation | Check sufficient balance | P2 | Integration | Yes |
| MPESA-014 | Limits | Enforce transaction limits | P1 | Unit | Yes |
| MPESA-015 | Limits | Enforce daily limits | P1 | Integration | Yes |
| MPESA-016 | Reversal | Handle automatic reversal | P2 | Integration | Yes |
| MPESA-017 | Sandbox | Use sandbox in test environment | P0 | Integration | Yes |
| MPESA-018 | Security | Encrypt sensitive data | P0 | Unit | Yes |
| MPESA-019 | Security | Mask phone numbers in logs | P0 | Unit | Yes |
| MPESA-020 | Error Handling | Handle network errors gracefully | P1 | E2E | Yes |

### 6. Offline Behavior

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| OFFLINE-001 | Detection | Detect network status change | P0 | Unit | Yes |
| OFFLINE-002 | Detection | Show offline indicator | P1 | E2E | Yes |
| OFFLINE-003 | Content | Access cached content offline | P0 | E2E | Yes |
| OFFLINE-004 | Content | Show download button when offline | P1 | E2E | Yes |
| OFFLINE-005 | Queue | Queue actions for sync | P1 | Integration | Yes |
| OFFLINE-006 | Queue | Sync when back online | P1 | Integration | Yes |
| OFFLINE-007 | Queue | Handle sync conflicts | P2 | Integration | Yes |
| OFFLINE-008 | Purchases | Queue purchase intent | P2 | E2E | Yes |
| OFFLINE-009 | Purchases | Complete purchase when online | P2 | E2E | Yes |
| OFFLINE-010 | Analytics | Queue events offline | P2 | Integration | Yes |
| OFFLINE-011 | Limits | Set cache size limits | P2 | Unit | Yes |
| OFFLINE-012 | Limits | LRU cache eviction | P2 | Unit | Yes |

### 7. Network Failure Handling

| ID | Feature | Test Case | Priority | Type | Automated |
|----|---------|-----------|----------|------|-----------|
| NETWORK-001 | Timeout | Handle request timeout | P0 | Integration | Yes |
| NETWORK-002 | Timeout | Show retry option | P1 | E2E | Yes |
| NETWORK-003 | Retry | Auto-retry with exponential backoff | P1 | Unit | Yes |
| NETWORK-004 | Retry | Max retry limit | P1 | Unit | Yes |
| NETWORK-005 | Intermittent | Handle intermittent connectivity | P1 | Integration | Yes |
| NETWORK-006 | Poor Quality | Degraded experience on slow network | P2 | E2E | Yes |
| NETWORK-007 | Error UI | Show user-friendly error messages | P1 | E2E | Yes |
| NETWORK-008 | Error Logging | Log network errors for debugging | P2 | Unit | Yes |

## Device/OS Compatibility Matrix

### Android Device Matrix

| Device | OS Version | Screen Size | Priority | Test Focus |
|--------|-----------|-------------|----------|------------|
| Samsung Galaxy S23 | Android 14 | 6.1" (FHD+) | P0 | Primary reference |
| Samsung Galaxy S21 | Android 13 | 6.2" (FHD+) | P0 | Backward compatibility |
| Google Pixel 8 | Android 14 | 6.2" (FHD+) | P0 | Latest Android |
| Google Pixel 6 | Android 13 | 6.4" (FHD+) | P1 | Mid-range |
| Xiaomi Redmi Note 12 | Android 13 | 6.67" (FHD+) | P1 | Popular device |
| OnePlus 11 | Android 13 | 6.7" (QHD+) | P1 | Performance test |
| Samsung Galaxy A14 | Android 13 | 6.6" (HD+) | P2 | Low-end device |
| Tecno Spark 10 | Android 13 | 6.6" (HD+) | P2 | African market |
| Huawei P40 Pro | Android 10 (HMS) | 6.58" | P2 | HMS devices |
| Samsung Galaxy Fold 4 | Android 14 | Foldable | P2 | Foldable support |
| Tablet (generic) | Android 12 | 10" | P3 | Tablet layout |

### OS Version Coverage

| Android Version | Market Share | Priority | Test Level |
|----------------|--------------|----------|------------|
| 14 (API 34) | 12% | P0 | Full suite |
| 13 (API 33) | 22% | P0 | Full suite |
| 12 (API 31-32) | 18% | P1 | Smoke + Critical |
| 11 (API 30) | 14% | P1 | Smoke tests |
| 10 (API 29) | 11% | P2 | Smoke tests |
| 9 (API 28) | 8% | P3 | Critical only |

### Screen Size/Resolution Matrix

| Category | Resolution | Density | Test Focus |
|----------|-----------|---------|------------|
| Small | < 720p | ldpi/mdpi | Layout overflow |
| Normal | 720p-1080p | hdpi/xhdpi | Standard testing |
| Large | 1080p-1440p | xxhdpi | High-res assets |
| Extra Large | > 1440p | xxxhdpi | Scaling |
| Foldable | Variable | Variable | Fold/unfold |

## Payment Scenario Test Cases

### MPesa Payment Flows

| Scenario | Steps | Expected Result | Priority |
|----------|-------|-----------------|----------|
| Successful Purchase | 1. Select content<br>2. Choose MPesa<br>3. Enter phone<br>4. Accept STK push<br>5. Receive callback | Content unlocked, confirmation shown | P0 |
| Cancelled STK Push | 1. Select content<br>2. Choose MPesa<br>3. Cancel on phone | Order cancelled, cart restored | P0 |
| Insufficient Balance | 1. Select content<br>2. Choose MPesa<br>3. STK shows insufficient funds | Error message, suggest top-up | P1 |
| Wrong PIN | 1. Select content<br>2. Choose MPesa<br>3. Enter wrong PIN | Retry option, max 3 attempts | P1 |
| Timeout | 1. Select content<br>2. Choose MPesa<br>3. Don't respond to STK | Timeout message, retry option | P1 |
| Network Failure | 1. Select content<br>2. Choose MPesa<br>3. Network drops | Queue request, retry when online | P1 |
| Duplicate Callback | 1. Complete purchase<br>2. Receive duplicate callback | Idempotent handling, no double charge | P0 |
| Late Callback | 1. Complete purchase<br>2. Callback delayed 5min | Poll for status, update when received | P1 |
| Reversed Transaction | 1. Complete purchase<br>2. MPesa auto-reverses | Refund processed, content locked | P2 |
| Daily Limit Exceeded | 1. Reach daily limit<br>2. Attempt purchase | Limit error, show remaining limit | P2 |
| Invalid Phone | 1. Enter invalid phone format<br>2. Submit | Validation error, format hint | P0 |
| Non-MPesa Number | 1. Enter non-MPesa number<br>2. Submit | Network error, suggest valid number | P1 |

### Payment Edge Cases

| Scenario | Description | Handling | Priority |
|----------|-------------|----------|----------|
| Concurrent Purchases | Two purchases at same time | Sequential processing | P1 |
| App Kill During Payment | User kills app mid-transaction | Recover on restart | P1 |
| Background During Payment | App backgrounded during STK | Resume and check status | P1 |
| Phone Switch | Different phone than account | Allow with verification | P2 |
| International Number | Non-Kenyan number | Block with message | P1 |
| Business Number | Paybill/Till instead of phone | Support both modes | P2 |
| Split Payment | Partial MPesa, partial other | Support multi-method | P3 |

## Security Test Cases

### Authentication Security

| ID | Test Case | Method | Priority |
|----|-----------|--------|----------|
| SEC-AUTH-001 | Brute force protection | Attempt 10 logins rapidly | P0 |
| SEC-AUTH-002 | SQL injection in login | Input: `' OR '1'='1` | P0 |
| SEC-AUTH-003 | XSS in username | Input: `<script>alert(1)</script>` | P0 |
| SEC-AUTH-004 | Token tampering | Modify JWT payload | P0 |
| SEC-AUTH-005 | Session fixation | Hijack session test | P1 |
| SEC-AUTH-006 | OTP brute force | Try all combinations | P0 |
| SEC-AUTH-007 | JWT expiration | Use expired token | P0 |
| SEC-AUTH-008 | Refresh token rotation | Reuse old refresh token | P1 |
| SEC-AUTH-009 | Secure storage | Extract tokens from device | P0 |
| SEC-AUTH-010 | Biometric bypass | Attempt bypass methods | P2 |

### Multi-Tenant Security

| ID | Test Case | Method | Priority |
|----|-----------|--------|----------|
| SEC-TENANT-001 | Tenant ID manipulation | Change tenant in request | P0 |
| SEC-TENANT-002 | Cross-tenant data access | Access other tenant's content | P0 |
| SEC-TENANT-003 | Tenant enumeration | Guess other tenant IDs | P1 |
| SEC-TENANT-004 | Subdomain takeover | Test tenant subdomains | P1 |
| SEC-TENANT-005 | Data leakage in cache | Check cache isolation | P0 |
| SEC-TENANT-006 | Payment to wrong tenant | Redirect payment | P0 |
| SEC-TENANT-007 | Admin escalation | Elevate tenant permissions | P0 |
| SEC-TENANT-008 | Config exposure | Access tenant configs | P1 |

### Payment Security

| ID | Test Case | Method | Priority |
|----|-----------|--------|----------|
| SEC-PAY-001 | Callback spoofing | Fake MPesa callback | P0 |
| SEC-PAY-002 | Amount tampering | Modify payment amount | P0 |
| SEC-PAY-003 | Replay attack | Replay valid callback | P0 |
| SEC-PAY-004 | Man-in-the-middle | Intercept payment flow | P0 |
| SEC-PAY-005 | Card/phone storage | Check PCI compliance | P0 |
| SEC-PAY-006 | Refund abuse | Excessive refund requests | P1 |
| SEC-PAY-007 | Price manipulation | Client-side price change | P0 |
| SEC-PAY-008 | Double spending | Same payment twice | P0 |

### Data Security

| ID | Test Case | Method | Priority |
|----|-----------|--------|----------|
| SEC-DATA-001 | Encryption at rest | Verify DB encryption | P0 |
| SEC-DATA-002 | Encryption in transit | Check TLS version | P0 |
| SEC-DATA-003 | PII masking | Check logs for PII | P0 |
| SEC-DATA-004 | Content DRM | Bypass content protection | P0 |
| SEC-DATA-005 | API key exposure | Check client-side keys | P0 |
| SEC-DATA-006 | Backup security | Verify backup encryption | P1 |
| SEC-DATA-007 | Data retention | Check purge policies | P1 |

## Performance Benchmarks

### Mobile App Performance

| Metric | Target | Acceptable | Poor | Test Method |
|--------|--------|------------|------|-------------|
| Cold start | < 2s | 2-3s | > 3s | Android Profiler |
| Warm start | < 1s | 1-1.5s | > 1.5s | Android Profiler |
| Screen transition | < 300ms | 300-500ms | > 500ms | Espresso |
| API call (cache hit) | < 50ms | 50-100ms | > 100ms | Logging |
| API call (network) | < 500ms | 500ms-1s | > 1s | Logging |
| Image load | < 200ms | 200-400ms | > 400ms | Manual |
| Video start | < 2s | 2-4s | > 4s | Manual |
| List scroll (60fps) | > 55fps | 45-55fps | < 45fps | GPU Profiler |
| Memory usage | < 150MB | 150-250MB | > 250MB | Memory Profiler |
| Battery drain | < 5%/hour | 5-10%/hour | > 10%/hour | Battery Stats |
| APK size | < 50MB | 50-100MB | > 100MB | Build output |

### Backend API Performance

| Endpoint | Target (p50) | Target (p95) | Target (p99) | Load Test |
|----------|--------------|--------------|--------------|-----------|
| GET /auth/login | 50ms | 100ms | 200ms | 1000 req/s |
| POST /auth/otp | 100ms | 200ms | 500ms | 500 req/s |
| GET /content | 100ms | 200ms | 400ms | 2000 req/s |
| GET /content/:id | 50ms | 150ms | 300ms | 2000 req/s |
| POST /content | 500ms | 1s | 2s | 100 req/s |
| POST /purchase | 200ms | 500ms | 1s | 500 req/s |
| POST /payment/mpesa | 300ms | 800ms | 1.5s | 200 req/s |
| GET /user/purchases | 100ms | 250ms | 500ms | 1000 req/s |
| Search | 200ms | 500ms | 1s | 500 req/s |

### Database Performance

| Query Type | Target | Acceptable | Poor | Notes |
|------------|--------|------------|------|-------|
| Simple SELECT | < 10ms | 10-50ms | > 50ms | Indexed queries |
| Complex JOIN | < 100ms | 100-300ms | > 300ms | With optimization |
| Write operation | < 50ms | 50-150ms | > 150ms | Single row |
| Bulk insert | < 1s/1000 rows | 1-3s | > 3s | Batch processing |
| Full-text search | < 200ms | 200-500ms | > 500ms | With indexes |
| Count query | < 50ms | 50-200ms | > 200ms | Approximate acceptable |

### MPesa Integration Performance

| Operation | Target | SLA | Test Method |
|-----------|--------|-----|-------------|
| STK Push initiation | < 2s | < 5s | Sandbox testing |
| Callback processing | < 500ms | < 2s | Webhook load test |
| Status query | < 1s | < 3s | API testing |
| End-to-end payment | < 30s | < 60s | E2E testing |
| Timeout handling | < 5s | < 10s | Manual test |
| Retry attempt | < 3s | < 5s | Automated test |

## Test Execution Schedule

### Pre-Commit
- Unit tests: < 2 minutes
- Linting: < 1 minute
- Static analysis: < 2 minutes

### Pre-Merge (PR)
- Full unit test suite: 5 minutes
- Integration tests: 15 minutes
- Smoke E2E tests: 10 minutes
- Security scan: 5 minutes
- Coverage check: 1 minute

### Nightly
- Full E2E suite: 30 minutes
- Performance benchmarks: 20 minutes
- Device compatibility: 60 minutes
- Load testing: 30 minutes

### Weekly
- Manual exploratory testing: 4 hours
- Security penetration testing: 2 hours
- Regression full suite: 2 hours

## Risk Assessment Matrix

| Area | Impact | Likelihood | Risk Level | Mitigation |
|------|--------|-----------|------------|------------|
| Payment failures | High | Medium | High | Extensive E2E testing |
| Tenant data leak | Critical | Low | High | Security + isolation tests |
| App crashes | High | Medium | High | Crash reporting + unit tests |
| Performance issues | Medium | High | Medium | Continuous monitoring |
| Offline data loss | High | Low | Medium | Backup + sync tests |
| API downtime | High | Low | Medium | Health checks + fallbacks |

## Test Data Requirements

### User Accounts
- Admin user per tenant
- Standard user per tenant
- Content creator per tenant
- Test user for payments

### Content Data
- 100+ content items per type
- Various file sizes (1MB - 1GB)
- Different formats (MP4, MP3, JPG, PNG, PDF)
- Mixed tenant ownership

### Payment Data
- Sandbox MPesa credentials
- Test phone numbers
- Various transaction amounts
- Success/failure scenarios

### Tenant Data
- 5+ test tenants
- Different configurations
- Custom branding assets
- Varied feature flags
