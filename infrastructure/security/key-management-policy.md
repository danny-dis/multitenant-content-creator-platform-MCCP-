# Android Signing Key Management Policy

**Document Version:** 1.0  
**Effective Date:** 2026-02-14  
**Review Cycle:** Quarterly  
**Owner:** Security Team  
**Classification:** Internal - Confidential  

---

## 1. Purpose and Scope

### 1.1 Purpose

This policy establishes the standards and procedures for managing Android signing keys across the multi-tenant creator platform. It ensures the confidentiality, integrity, and availability of signing keys while supporting secure application distribution.

### 1.2 Scope

This policy applies to:
- All Android application signing keys
- All personnel with access to signing infrastructure
- All systems that store or process signing keys
- All environments (development, staging, production, Play Store)

### 1.3 Objectives

1. Protect signing keys from unauthorized access
2. Ensure secure key generation and storage
3. Establish clear key lifecycle management
4. Enable compliance with security standards
5. Support multi-tenant platform requirements

---

## 2. Roles and Responsibilities

### 2.1 Security Team

**Primary Responsibilities:**
- Key generation and lifecycle management
- Access control implementation
- Audit and compliance oversight
- Incident response for key compromise

**Authorized Actions:**
- Generate all signing keys
- Rotate keys on schedule or emergency
- Approve key access requests
- Conduct security reviews

### 2.2 DevOps Team

**Primary Responsibilities:**
- CI/CD pipeline integration
- Secure secret injection
- Infrastructure maintenance
- Backup and recovery operations

**Authorized Actions:**
- Use keys in automated builds
- Rotate staging keys
- Access key metadata (not private keys)
- Configure signing infrastructure

### 2.3 Development Team

**Primary Responsibilities:**
- Debug key management
- Local development signing
- Testing and validation
- Security awareness

**Authorized Actions:**
- Use debug keystores
- Request staging access
- View public certificates
- Report key security issues

### 2.4 Platform Tenants

**Primary Responsibilities:**
- Tenant-specific key requests
- Compliance with platform policies
- Secure distribution of tenant apps

**Authorized Actions:**
- Request dedicated tenant keys
- Access their certificate fingerprints
- View key status information

---

## 3. Key Classification and Standards

### 3.1 Key Classifications

| Classification | Description | Examples |
|----------------|-------------|----------|
| **Critical** | Production signing keys | Production keystore, Play upload key |
| **High** | Shared environment keys | Staging keystore, CI/CD keys |
| **Standard** | Development keys | Debug keystores, local dev keys |

### 3.2 Cryptographic Standards

All signing keys MUST meet these minimum requirements:

| Parameter | Minimum | Recommended |
|-----------|---------|-------------|
| Algorithm | RSA | RSA |
| Key Size | 2048 bits | 3072 bits (production) |
| Digest | SHA-256 | SHA-256 |
| Validity | Per environment | Per environment |

### 3.3 Password Requirements

All keystore passwords MUST meet:
- **Minimum length:** 24 characters
- **Character classes:** At least 3 of 4 (uppercase, lowercase, digits, special)
- **Generation:** Cryptographically secure random
- **Storage:** Never in plain text, always encrypted
- **Rotation:** When key rotates or on suspected compromise

---

## 4. Key Lifecycle Management

### 4.1 Key Generation

#### 4.1.1 Generation Requirements

1. **Environment:** Keys must be generated in secure, isolated environments
2. **Network:** Production key generation must occur offline or in air-gapped systems
3. **Witness:** Production key generation requires two authorized personnel present
4. **Documentation:** All key generation must be logged with metadata

#### 4.1.2 Generation Procedure

```
1. Obtain approval from Security Lead
2. Prepare secure generation environment
3. Execute generation script with witness
4. Verify key integrity and parameters
5. Export certificate for reference
6. Create encrypted backup
7. Store passwords in approved vault
8. Update key inventory
9. Document generation event
```

### 4.2 Key Storage

#### 4.2.1 Storage Requirements by Classification

| Classification | Storage Method | Access Control |
|----------------|----------------|----------------|
| Critical | HSM + Encrypted Vault | Multi-factor + Dual-control |
| High | Encrypted Vault | Multi-factor |
| Standard | Encrypted storage | Role-based access |

#### 4.2.2 Approved Storage Systems

1. **Hardware Security Modules (HSM)**
   - AWS CloudHSM
   - Azure Dedicated HSM
   - Thales Luna 7

2. **Cloud Secret Management**
   - HashiCorp Vault
   - AWS Secrets Manager
   - Azure Key Vault
   - Google Cloud Secret Manager

3. **Password Managers**
   - 1Password Business
   - LastPass Enterprise
   - Bitwarden Enterprise

### 4.3 Key Usage

#### 4.3.1 Authorized Usage

| Key Type | Authorized Uses | Prohibited Uses |
|----------|----------------|-----------------|
| Production | Release builds, Play Store upload | Debug builds, local development |
| Staging | Staging builds, QA testing | Production releases, public distribution |
| Debug | Local development, unit testing | Any distribution, CI/CD builds |

#### 4.3.2 Signing Procedure

1. Verify build artifacts integrity
2. Retrieve key from secure storage
3. Sign with validated apksigner configuration
4. Verify signature on output
5. Log signing event
6. Clear key from memory

### 4.4 Key Rotation

#### 4.4.1 Rotation Schedule

| Environment | Rotation Frequency | Notification Lead |
|-------------|-------------------|-------------------|
| Production | 12 months | 90 days |
| Staging | 6 months | 30 days |
| Debug | On expiry | 30 days |
| Play Upload | On demand | As needed |

#### 4.4.2 Rotation Procedure

1. Generate new key pair
2. Test signing with new key
3. Update CI/CD with new key
4. Deploy staged rollout
5. Verify app updates work
6. Archive old key (retain for verification)
7. Revoke old key access
8. Update documentation

### 4.5 Key Destruction

#### 4.5.1 Destruction Triggers

- Scheduled key rotation completion
- Confirmed key compromise
- Project decommissioning
- Policy violation requiring revocation

#### 4.5.2 Destruction Procedure

1. Obtain destruction approval from Security Lead
2. Revoke all access to key
3. Delete from primary storage
4. Delete from all replicas
5. Remove from backups (per retention policy)
6. Document destruction event
7. Update key inventory

---

## 5. Access Control

### 5.1 Access Principles

1. **Least Privilege:** Grant minimum necessary access
2. **Need-to-Know:** Access based on job function
3. **Segregation of Duties:** Separate key generation from usage
4. **Dual Control:** Critical operations require two authorized personnel

### 5.2 Access Levels

| Level | Permissions | Eligible Roles |
|-------|-------------|----------------|
| Full | Generate, view, use, rotate, delete | Security Lead |
| Operational | View, use, rotate | DevOps Lead |
| Usage Only | Use in CI/CD | CI/CD Service Account |
| Read Only | View metadata, certificates | Developers, Auditors |

### 5.3 Access Request Process

```
1. Submit access request ticket
2. Manager approval
3. Security review
4. Access provisioning
5. Notification to requester
6. Audit log entry
```

### 5.4 Access Review

- **Quarterly:** Review all active access grants
- **On Termination:** Immediately revoke all access
- **On Transfer:** Review and adjust access within 48 hours

---

## 6. Audit and Compliance

### 6.1 Audit Requirements

All key operations must be logged:
- Key generation events
- Key access and usage
- Rotation activities
- Backup and recovery operations
- Access control changes

### 6.2 Log Retention

| Log Type | Retention Period |
|----------|------------------|
| Access logs | 7 years |
| Key change logs | 10 years |
| Audit reports | 7 years |

### 6.3 Compliance Standards

This policy supports compliance with:
- SOC 2 Type II
- ISO 27001
- GDPR Article 32
- PCI-DSS (where applicable)

---

## 7. Incident Response

### 7.1 Key Compromise Indicators

- Unauthorized key access alerts
- Suspicious signing activity
- Personnel termination with key access
- Lost or stolen equipment with key access
- Suspected malware on key management systems

### 7.2 Incident Response Procedure

```
1. DETECT (Immediate)
   - Identify potential compromise
   - Alert Security Lead
   - Preserve evidence

2. CONTAIN (Within 1 hour)
   - Revoke key access
   - Disable affected CI/CD pipelines
   - Isolate affected systems

3. ERADICATE (Within 4 hours)
   - Revoke compromised key
   - Generate replacement key
   - Update all systems

4. RECOVER (Within 24 hours)
   - Resume signing operations
   - Verify integrity
   - Update stakeholders

5. LESSONS LEARNED (Within 72 hours)
   - Conduct post-incident review
   - Update policies if needed
   - Document for future reference
```

### 7.3 Communication Plan

| Audience | Timing | Method |
|----------|--------|--------|
| Security Team | Immediate | PagerDuty + Slack |
| Executive Team | Within 1 hour | Email + Phone |
| Development Team | Within 4 hours | Email + Slack |
| Customers | If affected | Support portal |

---

## 8. Multi-Tenant Considerations

### 8.1 Tenant Key Isolation

1. Each tenant may have dedicated signing keys
2. Tenant keys must be cryptographically isolated
3. Tenant A cannot access Tenant B's keys
4. Platform maintains master key for platform-signed apps

### 8.2 Tenant Key Provisioning

```
1. Tenant requests dedicated signing key
2. Security reviews request
3. Generate tenant-specific key
4. Store with tenant isolation
5. Provide certificate fingerprint to tenant
6. Configure CI/CD for tenant builds
7. Document in tenant registry
```

### 8.3 Tenant Key Rotation

- Tenant may request rotation at any time
- Platform enforces minimum rotation period
- Rotation requires tenant notification
- Maintain key history for verification

---

## 9. Training and Awareness

### 9.1 Required Training

| Role | Training | Frequency |
|------|----------|-----------|
| All Engineering | Security awareness | Annual |
| DevOps | Key management procedures | Annual |
| Security | Advanced key management | Annual |
| New Hires | Key security fundamentals | Onboarding |

### 9.2 Training Topics

- Importance of signing key security
- Proper handling procedures
- Incident reporting
- Social engineering awareness
- Compliance requirements

---

## 10. Policy Violations

### 10.1 Prohibited Actions

- Sharing passwords outside authorized channels
- Storing keys in version control
- Using production keys for debug builds
- Accessing keys without authorization
- Failing to report suspected compromise
- Bypassing access controls

### 10.2 Violation Consequences

| Severity | Examples | Consequence |
|----------|----------|-------------|
| Low | Minor procedure deviation | Warning, retraining |
| Medium | Unapproved key access | Access suspension, investigation |
| High | Key exposure, compromise | Termination, legal action |

---

## 11. Exceptions

Exceptions to this policy may be granted by:
- Security Lead (for low-risk exceptions)
- CISO (for medium-risk exceptions)
- Executive team (for high-risk exceptions)

All exceptions must be:
- Documented with justification
- Time-limited
- Reviewed quarterly
- Reported to audit committee

---

## 12. Policy Maintenance

### 12.1 Review Schedule

- **Quarterly:** Policy effectiveness review
- **Annually:** Full policy revision
- **Ad-hoc:** After security incidents or major changes

### 12.2 Change Process

1. Submit change request
2. Security review
3. Stakeholder feedback
4. Approval (Security Lead + Legal)
5. Communication
6. Training update
7. Implementation

---

## 13. References

### 13.1 Internal Documents

- Android Signing Plan (`docs/security/apk-signing-plan.md`)
- Secrets Management Guide (`docs/security/secrets-management.md`)
- Incident Response Playbook
- CI/CD Security Standards

### 13.2 External References

- [Android Developer: Sign Your App](https://developer.android.com/studio/publish/app-signing)
- [Google Play App Signing](https://support.google.com/googleplay/android-developer/answer/7384423)
- [NIST SP 800-57: Key Management](https://csrc.nist.gov/publications/detail/sp/800-57-part-1/rev-5/final)
- [OWASP Mobile Security](https://owasp.org/www-project-mobile-security/)

---

## 14. Approval

| Role | Name | Date | Signature |
|------|------|------|-----------|
| CISO | [Name] | 2026-02-14 | _______________ |
| Security Lead | [Name] | 2026-02-14 | _______________ |
| DevOps Lead | [Name] | 2026-02-14 | _______________ |
| Legal Counsel | [Name] | 2026-02-14 | _______________ |

---

## 15. Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2026-02-14 | Security Team | Initial policy creation |

---

**Document Control:**
- Master copy stored in: `infrastructure/security/key-management-policy.md`
- Next review date: 2026-05-14
- Distribution: Security Team, DevOps, Mobile Team, HR, Legal
