# Storage Security Documentation

## Overview

This document defines the security model for the MCCCP object storage system, ensuring content protection, secure access control, and compliance with data privacy requirements.

**Security Principles:**
- Zero-trust architecture
- Defense in depth
- Principle of least privilege
- Encryption by default
- Immutable audit trails

---

## Presigned URL Strategy

### URL Types

| Type | Purpose | Expiry | Signed By |
|------|---------|--------|-----------|
| **Upload URL** | Direct client uploads | 15 minutes | Server |
| **Download URL** | Content access | 1-24 hours | Server |
| **Streaming URL** | Media playback | 4-6 hours | CDN |
| **Thumbnail URL** | Image previews | 7 days | CDN |
| **Admin URL** | Administrative access | 1 hour | IAM Role |

### URL Generation Workflow

```
┌─────────────┐     ┌──────────────┐     ┌──────────────┐
│   Client    │────▶│  API Server  │────▶│  S3/Storage  │
│  (Request)  │     │ (Auth + Sign)│     │ (Verify Sig) │
└─────────────┘     └──────────────┘     └──────────────┘
                           │
                           ▼
                    Presigned URL
                    (Time-limited,
                     IP-bound,
                     Action-specific)
```

### Upload Presigned URL

```python
import boto3
import time
from datetime import datetime, timedelta

s3 = boto3.client('s3')
BUCKET = 'mcccp-content-prod'

def generate_upload_url(
    tenant_id: str,
    content_id: str,
    filename: str,
    file_size: int,
    content_type: str,
    client_ip: str,
    expiry_minutes: int = 15
):
    """Generate presigned URL for direct client upload"""
    
    key = f"{tenant_id}/{content_id}/{filename}"
    
    # Validate file size (2GB max)
    if file_size > 2 * 1024 * 1024 * 1024:
        raise ValueError("File exceeds 2GB limit")
    
    # Security constraints
    conditions = [
        # Content length must match
        ["content-length-range", file_size, file_size],
        # Content type must match
        ["eq", "$Content-Type", content_type],
        # IP restriction (optional)
        ["eq", "$x-amz-meta-client-ip", client_ip],
        # Tenant validation
        ["eq", "$x-amz-meta-tenant-id", tenant_id],
        # Scan pending status
        ["eq", "$x-amz-meta-virus-scan-status", "pending"]
    ]
    
    fields = {
        'x-amz-meta-tenant-id': tenant_id,
        'x-amz-meta-content-id': content_id,
        'x-amz-meta-original-filename': filename,
        'x-amz-meta-client-ip': client_ip,
        'x-amz-meta-upload-timestamp': datetime.utcnow().isoformat(),
        'x-amz-meta-virus-scan-status': 'pending',
        'Content-Type': content_type
    }
    
    # Generate presigned POST (more secure than PUT for uploads)
    presigned = s3.generate_presigned_post(
        Bucket=BUCKET,
        Key=key,
        Fields=fields,
        Conditions=conditions,
        ExpiresIn=expiry_minutes * 60
    )
    
    return {
        'url': presigned['url'],
        'fields': presigned['fields'],
        'key': key,
        'expiresAt': (datetime.utcnow() + timedelta(minutes=expiry_minutes)).isoformat()
    }
```

### Download Presigned URL

```python
def generate_download_url(
    tenant_id: str,
    content_id: str,
    user_id: str,
    variant: str = None,
    ip_address: str = None,
    expiry_hours: int = 4
):
    """Generate presigned URL for content download"""
    
    # Verify purchase/ownership
    if not verify_content_access(tenant_id, content_id, user_id):
        raise PermissionError("User does not have access to this content")
    
    # Build key path
    if variant:
        key = f"{tenant_id}/{content_id}/variants/{variant}"
    else:
        # Get original from metadata
        metadata_key = f"{tenant_id}/{content_id}/metadata.json"
        metadata = get_content_metadata(metadata_key)
        original_filename = metadata['original']['filename']
        key = f"{tenant_id}/{content_id}/{original_filename}"
    
    # Get original filename for download
    head_response = s3.head_object(Bucket=BUCKET, Key=key)
    original_filename = head_response['Metadata'].get('original-filename', 'download')
    
    # Generate presigned URL
    params = {
        'Bucket': BUCKET,
        'Key': key,
        'ResponseContentDisposition': f'attachment; filename="{original_filename}"'
    }
    
    # Add IP restriction if provided
    if ip_address:
        params['x-amz-meta-client-ip'] = ip_address
    
    url = s3.generate_presigned_url(
        'get_object',
        Params=params,
        ExpiresIn=expiry_hours * 3600
    )
    
    # Log access
    audit_log.info({
        'event': 'presigned_url_generated',
        'tenantId': tenant_id,
        'contentId': content_id,
        'userId': user_id,
        'ipAddress': ip_address,
        'expiryHours': expiry_hours
    })
    
    return {
        'url': url,
        'expiresAt': (datetime.utcnow() + timedelta(hours=expiry_hours)).isoformat(),
        'filename': original_filename
    }
```

### Streaming Presigned URL

```python
def generate_streaming_url(
    tenant_id: str,
    content_id: str,
    quality: str = 'auto',
    user_id: str = None,
    expiry_hours: int = 6
):
    """Generate streaming URL with adaptive quality"""
    
    # Determine best quality variant
    if quality == 'auto':
        quality = determine_optimal_quality(tenant_id, content_id, user_id)
    
    key = f"{tenant_id}/{content_id}/variants/{content_id}_{quality}.mp4"
    
    # Use CDN signed URL instead of direct S3
    cdn_url = f"https://cdn.mcccp.com/{key}"
    
    # Sign with CloudFront key pair
    signed_url = cloudfront_signer.generate_presigned_url(
        url=cdn_url,
        expire_time=int(time.time()) + (expiry_hours * 3600)
    )
    
    return {
        'url': signed_url,
        'quality': quality,
        'expiresAt': (datetime.utcnow() + timedelta(hours=expiry_hours)).isoformat()
    }
```

---

## Signed URL Expiration Policies

### Default Expiration Times

| Content Type | Default Expiry | Max Expiry | Justification |
|-------------|----------------|------------|---------------|
| Upload URLs | 15 minutes | 1 hour | Short-lived, one-time use |
| Download URLs (purchased) | 24 hours | 7 days | Balance security vs UX |
| Download URLs (preview) | 1 hour | 4 hours | Limited access content |
| Streaming URLs | 6 hours | 24 hours | Playback session duration |
| Thumbnail URLs | 7 days | 30 days | Static content, low risk |
| Admin URLs | 1 hour | 4 hours | Privileged access |
| Share URLs | 24 hours | 7 days | External sharing |

### Dynamic Expiry Adjustment

```python
def calculate_expiry(tenant_id, content_id, user_context):
    """Calculate optimal expiry based on context"""
    
    base_expiry = 3600  # 1 hour default
    
    # Adjust based on user tier
    if user_context['tier'] == 'premium':
        base_expiry *= 2  # 2x longer for premium
    
    # Adjust based on content value
    content_metadata = get_content_metadata(tenant_id, content_id)
    if content_metadata.get('isPurchased'):
        base_expiry *= 24  # 24 hours for purchased content
    
    # Adjust based on risk score
    risk_score = calculate_risk_score(user_context)
    if risk_score > 0.8:
        base_expiry = min(base_expiry, 1800)  # Max 30 min for high risk
    
    # Apply absolute limits
    return min(base_expiry, 7 * 24 * 3600)  # Never exceed 7 days
```

### URL Revocation

```python
class URLRevocationManager:
    """Manages early revocation of presigned URLs"""
    
    def __init__(self):
        self.revocation_cache = redis.Redis()
    
    def revoke_urls_for_content(self, tenant_id, content_id):
        """Revoke all active URLs for specific content"""
        revocation_key = f"revoke:{tenant_id}:{content_id}"
        self.revocation_cache.setex(
            revocation_key,
            7 * 24 * 3600,  # 7 days
            datetime.utcnow().isoformat()
        )
    
    def is_url_revoked(self, tenant_id, content_id):
        """Check if URL is revoked"""
        revocation_key = f"revoke:{tenant_id}:{content_id}"
        return self.revocation_cache.exists(revocation_key)
    
    def revoke_urls_for_user(self, user_id):
        """Revoke all URLs for user (e.g., account compromise)"""
        # Add user to revocation list
        self.revocation_cache.sadd('revoked_users', user_id)
        self.revocation_cache.expire('revoked_users', 24 * 3600)
```

---

## Access Control Patterns

### IAM Policy Structure

#### Application Server Role

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowContentBucketAccess",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:GetObjectVersion",
        "s3:DeleteObjectVersion"
      ],
      "Resource": [
        "arn:aws:s3:::mcccp-content-*",
        "arn:aws:s3:::mcccp-content-*/*"
      ],
      "Condition": {
        "StringEquals": {
          "s3:x-amz-server-side-encryption": "AES256"
        }
      }
    },
    {
      "Sid": "DenyUnencryptedUploads",
      "Effect": "Deny",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::mcccp-content-*/*",
      "Condition": {
        "StringNotEquals": {
          "s3:x-amz-server-side-encryption": "AES256"
        }
      }
    },
    {
      "Sid": "AllowUploadsBucket",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:AbortMultipartUpload",
        "s3:ListMultipartUploadParts",
        "s3:ListBucketMultipartUploads"
      ],
      "Resource": [
        "arn:aws:s3:::mcccp-uploads-*",
        "arn:aws:s3:::mcccp-uploads-*/*"
      ]
    },
    {
      "Sid": "DenyProductionDataInDev",
      "Effect": "Deny",
      "Action": "s3:*",
      "Resource": "arn:aws:s3:::mcccp-content-prod*",
      "Condition": {
        "StringNotEquals": {
          "aws:RequestedRegion": ["us-east-1", "eu-west-1"]
        }
      }
    }
  ]
}
```

#### Virus Scanner Lambda Role

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ReadUploadsForScanning",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:GetObjectTagging"
      ],
      "Resource": "arn:aws:s3:::mcccp-uploads-*/*"
    },
    {
      "Sid": "WriteScanResults",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectTagging",
        "s3:PutObjectAcl"
      ],
      "Resource": [
        "arn:aws:s3:::mcccp-content-*/*",
        "arn:aws:s3:::mcccp-content-*/system/virus-scans/*"
      ]
    },
    {
      "Sid": "MoveCleanContent",
      "Effect": "Allow",
      "Action": [
        "s3:CopyObject",
        "s3:DeleteObject"
      ],
      "Resource": [
        "arn:aws:s3:::mcccp-uploads-*/*",
        "arn:aws:s3:::mcccp-content-*/*"
      ],
      "Condition": {
        "StringEquals": {
          "s3:x-amz-metadata-virus-scan-status": "clean"
        }
      }
    }
  ]
}
```

### Bucket Policy

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::mcccp-content-prod",
        "arn:aws:s3:::mcccp-content-prod/*"
      ],
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    },
    {
      "Sid": "DenyUnencryptedStorage",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::mcccp-content-prod/*",
      "Condition": {
        "StringNotEquals": {
          "s3:x-amz-server-side-encryption": "AES256"
        }
      }
    },
    {
      "Sid": "AllowCloudFrontAccess",
      "Effect": "Allow",
      "Principal": {
        "CanonicalUser": "CLOUDFRONT_OAI_ID"
      },
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::mcccp-content-prod/*",
      "Condition": {
        "StringEquals": {
          "s3:x-amz-meta-cdn-enabled": "true"
        }
      }
    },
    {
      "Sid": "EnforceVPCEndpoint",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::mcccp-content-prod",
        "arn:aws:s3:::mcccp-content-prod/*"
      ],
      "Condition": {
        "StringNotEquals": {
          "aws:SourceVpce": "vpce-123456789abcdef"
        }
      }
    }
  ]
}
```

### Multi-Tenant Isolation

```python
class TenantIsolation:
    """Enforce tenant-level access control"""
    
    def validate_tenant_access(self, user_token, requested_tenant_id):
        """Verify user can access tenant's content"""
        user_tenants = get_user_tenants(user_token.sub)
        
        if requested_tenant_id not in user_tenants:
            raise PermissionError(f"Access denied to tenant {requested_tenant_id}")
        
        return True
    
    def sanitize_key(self, tenant_id, user_provided_path):
        """Prevent path traversal attacks"""
        # Normalize and validate path
        clean_path = os.path.normpath(user_provided_path)
        
        # Ensure path doesn't escape tenant directory
        if clean_path.startswith('..') or clean_path.startswith('/'):
            raise ValueError("Invalid path: directory traversal detected")
        
        # Ensure key starts with tenant prefix
        full_key = f"{tenant_id}/{clean_path}"
        
        # Double-check no escape
        parts = full_key.split('/')
        if parts[0] != tenant_id:
            raise ValueError("Path validation failed")
        
        return full_key
    
    def enforce_quota(self, tenant_id, upload_size):
        """Enforce per-tenant storage quotas"""
        current_usage = get_tenant_storage_usage(tenant_id)
        quota = get_tenant_quota(tenant_id)
        
        if current_usage + upload_size > quota.limit:
            raise QuotaExceededError(
                f"Storage quota exceeded: {current_usage}/{quota.limit}"
            )
```

---

## Encryption at Rest

### Server-Side Encryption (SSE)

**Default:** AWS KMS with Customer Managed Key (CMK)

```python
def put_object_encrypted(key, data, tenant_id):
    """Upload with server-side encryption"""
    
    s3.put_object(
        Bucket=BUCKET,
        Key=key,
        Body=data,
        ServerSideEncryption='aws:kms',
        SSEKMSKeyId='arn:aws:kms:us-east-1:ACCOUNT:key/CONTENT_KEY_ID',
        SSEKMSEncryptionContext={
            'tenantId': tenant_id,
            'purpose': 'content-storage'
        }
    )
```

### Encryption Configuration

```json
{
  "Rules": [
    {
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "aws:kms",
        "KMSMasterKeyID": "arn:aws:kms:us-east-1:ACCOUNT:key/CONTENT_KEY_ID"
      },
      "BucketKeyEnabled": true
    }
  ]
}
```

### Key Rotation

| Key Type | Rotation Period | Method |
|----------|----------------|---------|
| AWS Managed (SSE-S3) | Automatic | AWS managed |
| Customer Managed (SSE-KMS) | 90 days | Automatic rotation |
| Customer Provided (SSE-C) | Manual | Customer responsibility |

### Encryption Levels

```python
class EncryptionLevels:
    """Different encryption levels for different data types"""
    
    STANDARD = {
        'algorithm': 'AES256',
        'description': 'SSE-S3 for non-sensitive content'
    }
    
    SENSITIVE = {
        'algorithm': 'aws:kms',
        'key_id': 'arn:aws:kms:region:account:key/CONTENT_KEY',
        'description': 'SSE-KMS for purchased content'
    }
    
    HIGHLY_SENSITIVE = {
        'algorithm': 'aws:kms',
        'key_id': 'arn:aws:kms:region:account:key/PREMIUM_KEY',
        'context': {'dataClassification': 'restricted'},
        'description': 'Dedicated key for premium/unreleased content'
    }
```

---

## Encryption in Transit

### TLS Configuration

**Minimum TLS Version:** 1.2  
**Preferred TLS Version:** 1.3  
**Cipher Suites:**
- TLS_AES_256_GCM_SHA384
- TLS_CHACHA20_POLY1305_SHA256
- ECDHE-RSA-AES256-GCM-SHA384

### S3 Endpoint Configuration

```python
# Force TLS 1.2+
s3 = boto3.client(
    's3',
    config=botocore.config.Config(
        retries={'max_attempts': 3},
        # Enforce TLS
        proxies={'https': ''}
    )
)
```

### Bucket Policy Enforcement

```json
{
  "Sid": "DenyTLS12OrLower",
  "Effect": "Deny",
  "Principal": "*",
  "Action": "s3:*",
  "Resource": "arn:aws:s3:::mcccp-content-prod/*",
  "Condition": {
    "NumericLessThan": {
      "s3:TlsVersion": 1.2
    }
  }
}
```

---

## Content Security

### Virus Scanning

```python
class VirusScanner:
    """Integrated virus scanning workflow"""
    
    def scan_upload(self, bucket, key, tenant_id, content_id):
        """Scan uploaded content before making available"""
        
        # Download to temp (isolated environment)
        temp_path = f"/tmp/scans/{tenant_id}/{content_id}"
        os.makedirs(os.path.dirname(temp_path), exist_ok=True)
        
        s3.download_file(bucket, key, temp_path)
        
        # Scan with ClamAV
        scan_result = self.clamav.scan(temp_path)
        
        if scan_result['infected']:
            # Quarantine file
            self.quarantine_file(bucket, key, scan_result)
            return {'status': 'infected', 'threats': scan_result['threats']}
        
        # Mark as clean and move to production
        self.mark_clean(bucket, key, tenant_id, content_id)
        return {'status': 'clean'}
    
    def quarantine_file(self, bucket, key, scan_result):
        """Move infected file to quarantine"""
        quarantine_key = key.replace('uploads/temp/', 'system/quarantine/')
        
        # Copy with quarantine metadata
        s3.copy_object(
            Bucket=bucket,
            CopySource={'Bucket': bucket, 'Key': key},
            Key=quarantine_key,
            Metadata={
                'quarantine-reason': 'virus-detected',
                'threats': json.dumps(scan_result['threats']),
                'quarantine-time': datetime.utcnow().isoformat()
            },
            MetadataDirective='REPLACE'
        )
        
        # Delete original
        s3.delete_object(Bucket=bucket, Key=key)
        
        # Alert security team
        security_alert.send({
            'type': 'malware-detected',
            'bucket': bucket,
            'key': key,
            'threats': scan_result['threats']
        })
```

### Content Validation

```python
def validate_content_integrity(key, expected_checksum):
    """Verify file hasn't been tampered with"""
    
    # Calculate SHA256
    response = s3.get_object(Bucket=BUCKET, Key=key)
    hasher = hashlib.sha256()
    
    for chunk in response['Body'].iter_chunks():
        hasher.update(chunk)
    
    actual_checksum = hasher.hexdigest()
    
    if actual_checksum != expected_checksum:
        security_alert.send({
            'type': 'integrity-violation',
            'key': key,
            'expected': expected_checksum,
            'actual': actual_checksum
        })
        raise IntegrityError("File integrity check failed")
```

---

## Audit & Compliance

### Access Logging

```json
{
  "LoggingEnabled": {
    "TargetBucket": "mcccp-logs-prod",
    "TargetPrefix": "access-logs/",
    "TargetGrants": [
      {
        "Grantee": {
          "Type": "Group",
          "URI": "http://acs.amazonaws.com/groups/s3/LogDelivery"
        },
        "Permission": "WRITE"
      }
    ]
  }
}
```

### CloudTrail Integration

```json
{
  "EventSelectors": [
    {
      "ReadWriteType": "All",
      "IncludeManagementEvents": true,
      "DataResources": [
        {
          "Type": "AWS::S3::Object",
          "Values": ["arn:aws:s3:::mcccp-content-prod/*"]
        }
      ]
    }
  ]
}
```

### Audit Log Schema

```json
{
  "timestamp": "2024-01-13T10:30:00Z",
  "eventType": "object_access",
  "eventSource": "s3",
  "requestId": "REQUEST_ID",
  "sourceIPAddress": "203.0.113.45",
  "userAgent": "Android-App/2.1.0",
  "userIdentity": {
    "type": "AssumedRole",
    "principalId": "user-123",
    "arn": "arn:aws:sts::account:assumed-role/app-role/user-123",
    "accountId": "123456789"
  },
  "requestParameters": {
    "bucketName": "mcccp-content-prod",
    "key": "creator-123/content-456/video.mp4",
    "x-amz-meta-tenant-id": "creator-123"
  },
  "responseElements": {
    "x-amz-request-id": "REQUEST_ID",
    "x-amz-id-2": "LONG_ID"
  },
  "resources": [
    {
      "type": "AWS::S3::Object",
      "ARN": "arn:aws:s3:::mcccp-content-prod/creator-123/content-456/video.mp4"
    }
  ],
  "additionalEventData": {
    "bytesTransferredIn": 0,
    "bytesTransferredOut": 157286400,
    "x-amz-meta-content-id": "content-456",
    "accessMethod": "presigned_url"
  }
}
```

### Data Retention

| Data Type | Retention Period | Storage |
|-----------|-----------------|---------|
| Access logs | 7 years | Glacier |
| CloudTrail | 10 years | S3 + SIEM |
| Audit events | 10 years | DynamoDB |
| Presigned URL logs | 1 year | CloudWatch |

---

## Security Best Practices

### Checklist

#### Bucket Configuration
- [ ] Block all public access (account and bucket level)
- [ ] Enable versioning
- [ ] Enable MFA delete
- [ ] Configure object lock (for compliance)
- [ ] Enable logging
- [ ] Enable CloudTrail data events
- [ ] Configure lifecycle policies
- [ ] Set up cross-region replication
- [ ] Configure event notifications

#### Encryption
- [ ] Enable default encryption (SSE-KMS preferred)
- [ ] Use customer-managed KMS keys
- [ ] Enable key rotation
- [ ] Enforce TLS 1.2+ in transit
- [ ] Configure bucket policies to deny unencrypted uploads

#### Access Control
- [ ] Implement least privilege IAM policies
- [ ] Use IAM roles (not access keys)
- [ ] Enable VPC endpoints
- [ ] Configure bucket policies for VPCE enforcement
- [ ] Implement tenant isolation
- [ ] Use presigned URLs with minimal expiry

#### Monitoring
- [ ] Enable CloudWatch metrics
- [ ] Configure Security Hub
- [ ] Set up GuardDuty for threat detection
- [ ] Enable Macie for sensitive data discovery
- [ ] Configure alerts for anomalous access

#### Compliance
- [ ] Enable object lock (WORM)
- [ ] Configure legal holds when required
- [ ] Implement data classification tags
- [ ] Set up compliance reports
- [ ] Regular security audits

### Security Testing

```python
class SecurityTests:
    """Automated security validation"""
    
    def test_no_public_access(self):
        """Verify bucket is not publicly accessible"""
        response = s3.get_bucket_policy_status(Bucket=BUCKET)
        assert response['PolicyStatus']['IsPublic'] == False
    
    def test_encryption_enforced(self):
        """Verify encryption is mandatory"""
        try:
            # Attempt unencrypted upload
            s3.put_object(
                Bucket=BUCKET,
                Key='test-unencrypted',
                Body=b'test',
                ServerSideEncryption=''  # Empty to test enforcement
            )
            assert False, "Unencrypted upload should fail"
        except ClientError as e:
            assert e.response['Error']['Code'] == 'AccessDenied'
    
    def test_tenant_isolation(self):
        """Verify tenants cannot access other tenants' data"""
        tenant_a_key = 'tenant-a/test-file'
        tenant_b_token = get_tenant_b_token()
        
        # Try to access tenant A's content with tenant B's credentials
        try:
            generate_download_url('tenant-a', 'test', tenant_b_token)
            assert False, "Cross-tenant access should fail"
        except PermissionError:
            pass
    
    def test_url_expiration(self):
        """Verify presigned URLs expire correctly"""
        url = generate_upload_url('tenant', 'content', 'test.txt', 1)
        
        # Wait for expiry
        time.sleep(70)
        
        # Attempt to use expired URL
        response = requests.put(url['url'], data=b'test')
        assert response.status_code == 403
```

---

## Incident Response

### Response Playbook

#### Unauthorized Access Detected

1. **Immediate Actions (0-5 minutes)**
   - Revoke all presigned URLs for affected content
   - Disable affected IAM credentials
   - Block source IP in WAF

2. **Investigation (5-30 minutes)**
   - Review CloudTrail logs
   - Identify scope of access
   - Check for data exfiltration
   - Preserve evidence

3. **Containment (30-60 minutes)**
   - Rotate exposed credentials
   - Enable additional logging
   - Notify affected tenants

4. **Recovery (1-24 hours)**
   - Restore from backups if needed
   - Implement additional controls
   - Update security policies

#### Ransomware/Malware Detection

1. Isolate infected content
2. Scan all tenant content
3. Quarantine suspicious files
4. Notify affected users
5. Restore from clean backups

### Security Contacts

| Role | Contact | Escalation Time |
|------|---------|----------------|
| Security On-Call | security@mcccp.com | 5 minutes |
| Engineering Lead | eng-leads@mcccp.com | 15 minutes |
| Legal/Compliance | legal@mcccp.com | 1 hour |
| Executive Team | exec@mcccp.com | 4 hours |
