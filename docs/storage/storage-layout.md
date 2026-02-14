# Object Storage Layout

## Overview

This document defines the object storage architecture for the Multi-tenant Creator Content Platform (MCCCP), supporting unlimited content per creator with secure, scalable, and CDN-optimized delivery.

**Storage Provider**: S3-compatible (AWS S3, MinIO, or compatible services)  
**Max File Size**: 2GB per file  
**Storage Class**: Standard (hot storage for immediate access)

---

## Bucket Structure

### Primary Buckets

| Bucket | Purpose | Region |
|--------|---------|--------|
| `mcccp-content-{env}` | Primary content storage | Multi-region |
| `mcccp-uploads-{env}` | Temporary upload staging | Same region as API |
| `mcccp-archive-{env}` | Long-term archived content | Cold storage region |

### Environment Naming

- **Production**: `mcccp-content-prod`
- **Staging**: `mcccp-content-staging`
- **Development**: `mcccp-content-dev`

---

## Folder/Object Organization

### Content Structure

```
mcccp-content-{env}/
├── {tenantId}/                          # Creator/tenant root
│   ├── {contentId}/                     # Individual content item
│   │   ├── {filename}.{ext}             # Original file
│   │   ├── metadata.json                # Content metadata
│   │   ├── variants/                    # Processed versions
│   │   │   ├── {filename}_1080p.mp4    # Video variants
│   │   │   ├── {filename}_720p.mp4
│   │   │   └── {filename}_audio.mp3
│   │   └── thumbnails/
│   │       ├── thumb_320x180.jpg       # Small thumbnail
│   │       ├── thumb_640x360.jpg       # Medium thumbnail
│   │       └── thumb_1280x720.jpg      # Large thumbnail
│   └── .tenant-config.json              # Per-tenant configuration
├── uploads/
│   └── temp/
│       └── {uploadId}/
│           ├── chunk_0001               # Multipart upload chunks
│           ├── chunk_0002
│           └── manifest.json
├── archive/
│   └── {tenantId}/
│       └── {contentId}/
│           └── {filename}.{ext}
└── system/
    └── virus-scans/
        └── {scanId}.json
```

### Path Patterns

| Resource Type | Pattern | Example |
|--------------|---------|---------|
| Original Content | `{tenantId}/{contentId}/{filename}.{ext}` | `creator-123/content-456/video.mp4` |
| Video Variants | `{tenantId}/{contentId}/variants/{filename}_{quality}.{ext}` | `creator-123/content-456/variants/video_1080p.mp4` |
| Thumbnails | `{tenantId}/{contentId}/thumbnails/thumb_{width}x{height}.{ext}` | `creator-123/content-456/thumbnails/thumb_320x180.jpg` |
| Audio Only | `{tenantId}/{contentId}/variants/{filename}_audio.mp3` | `creator-123/content-456/variants/video_audio.mp3` |
| Metadata | `{tenantId}/{contentId}/metadata.json` | `creator-123/content-456/metadata.json` |
| Temporary Uploads | `uploads/temp/{uploadId}/chunk_{sequence}` | `uploads/temp/upload-789/chunk_0001` |
| Archived Content | `archive/{tenantId}/{contentId}/{filename}.{ext}` | `archive/creator-123/content-456/video.mp4` |

---

## Content ID Generation

### Format
```
{tenant-prefix}-{timestamp}-{random}
```

**Components:**
- `tenant-prefix`: First 8 chars of tenantId hash (collision resistance)
- `timestamp`: Unix timestamp in milliseconds (chronological sorting)
- `random`: 8-character alphanumeric (uniqueness)

**Example:** `a3f9b2c1-1707830400000-x7k9m2p4`

---

## Metadata Conventions

### Object Metadata (S3 Headers)

| Metadata Key | Purpose | Example |
|-------------|---------|---------|
| `x-amz-meta-tenant-id` | Owner identification | `creator-123` |
| `x-amz-meta-content-id` | Content reference | `content-456` |
| `x-amz-meta-content-type` | MIME type | `video/mp4` |
| `x-amz-meta-file-category` | Classification | `video`/`audio`/`image`/`document` |
| `x-amz-meta-original-filename` | User's filename | `My Awesome Video.mp4` |
| `x-amz-meta-upload-timestamp` | ISO 8601 timestamp | `2024-01-13T10:30:00Z` |
| `x-amz-meta-checksum-sha256` | Integrity verification | `a1b2c3d4...` |
| `x-amz-meta-virus-scan-status` | Security status | `clean`/`infected`/`pending` |
| `x-amz-meta-content-disposition` | Download behavior | `attachment; filename="video.mp4"` |
| `x-amz-meta-access-tier` | Storage tier | `hot`/`warm`/`cold` |
| `x-amz-meta-cdn-enabled` | CDN flag | `true` |

### Metadata JSON Structure

```json
{
  "contentId": "content-456",
  "tenantId": "creator-123",
  "version": "2.0",
  "createdAt": "2024-01-13T10:30:00Z",
  "updatedAt": "2024-01-13T10:35:00Z",
  "original": {
    "filename": "My Awesome Video.mp4",
    "size": 157286400,
    "mimeType": "video/mp4",
    "checksum": "sha256:a1b2c3d4...",
    "duration": 300.5,
    "resolution": "1920x1080"
  },
  "variants": [
    {
      "path": "variants/video_1080p.mp4",
      "quality": "1080p",
      "size": 104857600,
      "bitrate": "5000k"
    },
    {
      "path": "variants/video_720p.mp4",
      "quality": "720p",
      "size": 52428800,
      "bitrate": "2500k"
    },
    {
      "path": "variants/video_audio.mp3",
      "quality": "audio-only",
      "size": 12582912
    }
  ],
  "thumbnails": [
    {
      "path": "thumbnails/thumb_320x180.jpg",
      "width": 320,
      "height": 180
    },
    {
      "path": "thumbnails/thumb_640x360.jpg",
      "width": 640,
      "height": 360
    }
  ],
  "security": {
    "virusScanStatus": "clean",
    "scannedAt": "2024-01-13T10:32:00Z",
    "scanId": "scan-abc123"
  },
  "cdn": {
    "enabled": true,
    "invalidatedAt": "2024-01-13T10:35:00Z"
  },
  "lifecycle": {
    "accessCount": 42,
    "lastAccessed": "2024-01-14T08:15:00Z",
    "tier": "hot"
  }
}
```

---

## Lifecycle Policies

### Temporary Uploads Cleanup

**Rule:** Delete incomplete multipart uploads after 7 days

```json
{
  "Rules": [
    {
      "ID": "cleanup-incomplete-uploads",
      "Status": "Enabled",
      "Filter": {
        "Prefix": "uploads/temp/"
      },
      "AbortIncompleteMultipartUpload": {
        "DaysAfterInitiation": 7
      }
    }
  ]
}
```

### Content Lifecycle

| Tier | Criteria | Action |
|------|----------|--------|
| **Hot** | Accessed within 30 days | Keep in Standard |
| **Warm** | No access for 30-90 days | Move to Infrequent Access |
| **Cold** | No access for 90+ days | Move to Glacier |
| **Archive** | Deleted by tenant | Move to archive bucket |

```json
{
  "Rules": [
    {
      "ID": "transition-to-warm",
      "Status": "Enabled",
      "Filter": {
        "Prefix": ""
      },
      "Transitions": [
        {
          "Days": 30,
          "StorageClass": "STANDARD_IA"
        }
      ]
    },
    {
      "ID": "transition-to-cold",
      "Status": "Enabled",
      "Filter": {
        "Prefix": ""
      },
      "Transitions": [
        {
          "Days": 90,
          "StorageClass": "GLACIER"
        }
      ]
    }
  ]
}
```

### Permanent Preservation Rule

**Purchased Content Protection:**
- Content with `purchased=true` metadata never transitions to cold storage
- Minimum retention: 100 years
- Legal hold on archived versions

---

## CORS Configuration

### Web Dashboard Access

```xml
<?xml version="1.0" encoding="UTF-8"?>
<CORSConfiguration>
  <CORSRule>
    <AllowedOrigin>https://dashboard.mcccp.com</AllowedOrigin>
    <AllowedOrigin>https://*.mcccp.com</AllowedOrigin>
    <AllowedMethod>GET</AllowedMethod>
    <AllowedMethod>PUT</AllowedMethod>
    <AllowedMethod>POST</AllowedMethod>
    <AllowedMethod>DELETE</AllowedMethod>
    <AllowedHeader>*</AllowedHeader>
    <ExposeHeader>ETag</ExposeHeader>
    <ExposeHeader>x-amz-meta-*</ExposeHeader>
    <ExposeHeader>Content-Type</ExposeHeader>
    <ExposeHeader>Content-Length</ExposeHeader>
    <MaxAgeSeconds>3600</MaxAgeSeconds>
  </CORSRule>
</CORSConfiguration>
```

### API Direct Upload

```xml
<CORSConfiguration>
  <CORSRule>
    <AllowedOrigin>https://api.mcccp.com</AllowedOrigin>
    <AllowedMethod>PUT</AllowedMethod>
    <AllowedMethod>POST</AllowedMethod>
    <AllowedHeader>Content-Type</AllowedHeader>
    <AllowedHeader>x-amz-meta-*</AllowedHeader>
    <AllowedHeader>Authorization</AllowedHeader>
    <MaxAgeSeconds>300</MaxAgeSeconds>
  </CORSRule>
</CORSConfiguration>
```

---

## CDN Integration Strategy

### Architecture

```
┌─────────────┐     ┌──────────────┐     ┌──────────────┐
│   Client    │────▶│  CDN Edge    │────▶│  S3 Origin   │
│  (Android)  │     │  (CloudFront │     │  (Private)   │
└─────────────┘     │   /Fastly)   │     └──────────────┘
       │            └──────────────┘            │
       │                   │                    │
       └───────────────────┴────────────────────┘
                    Presigned URLs
```

### CDN Configuration

**CloudFront Distribution Settings:**

| Setting | Value |
|---------|-------|
| Origin Domain | `mcccp-content-prod.s3.amazonaws.com` |
| Origin Access Identity | Restrict bucket access |
| Viewer Protocol | HTTPS only |
| Cache Policy | Managed-CachingOptimized |
| TTL | 1 year (immutable content) |
| Price Class | Use all edge locations |

### Cache Behavior

| Path Pattern | Cache TTL | Query String |
|-------------|-----------|--------------|
| `*/thumbnails/*` | 1 year | Forward none |
| `*/variants/*` | 1 year | Forward none |
| `*/metadata.json` | 1 hour | Forward none |
| `uploads/temp/*` | No cache | Forward all |

### Cache Invalidation Strategy

```python
# Invalidate on content update
def invalidate_content(tenant_id: str, content_id: str):
    paths = [
        f"/{tenant_id}/{content_id}/*",
        f"/{tenant_id}/{content_id}/metadata.json"
    ]
    cloudfront.create_invalidation(
        DistributionId='DIST_ID',
        InvalidationBatch={
            'Paths': {'Items': paths, 'Quantity': len(paths)},
            'CallerReference': str(time.time())
        }
    )
```

### Signed CDN URLs

Instead of direct S3 presigned URLs, use CDN signed URLs:

```python
def generate_cdn_url(content_path: str, expiry_seconds: int = 3600):
    url = f"https://cdn.mcccp.com/{content_path}"
    signed_url = cloudfront_signer.generate_presigned_url(
        url=url,
        expire_time=int(time.time()) + expiry_seconds
    )
    return signed_url
```

**Benefits:**
- Faster global delivery via edge caching
- Reduced S3 request costs
- DDoS protection
- Geographic restriction support

---

## Versioning Strategy

### Object Versioning

**Enabled for:** Primary content bucket  
**Retention:** Keep all versions indefinitely for purchased content

| Scenario | Behavior |
|----------|----------|
| Content update | New version created, old retained |
| Accidental delete | Version restored from marker |
| Metadata update | New metadata.json version |
| Purge | Delete marker added, versions retained |

### Version ID Format

```
{timestamp}-{random-hex}
```

**Example:** `1707830400000-a1b2c3d4e5f6`

---

## Storage Limits & Quotas

### Per-Tenant Limits

| Metric | Soft Limit | Hard Limit |
|--------|-----------|------------|
| Storage per tenant | 10 TB | 100 TB |
| Files per tenant | 1,000,000 | 10,000,000 |
| Max file size | 2 GB | 2 GB |
| Max upload concurrency | 10 | 50 |
| Multipart chunk size | 10 MB | 100 MB |

### Rate Limits

| Operation | Rate Limit |
|-----------|-----------|
| Uploads per minute | 100 |
| Downloads per minute | 10,000 |
| Presigned URL generation | 1,000/min |
| List operations | 100/min |

---

## Monitoring & Alerting

### Key Metrics

| Metric | Threshold | Action |
|--------|-----------|--------|
| Storage growth | >50% in 24h | Alert + investigate |
| Failed uploads | >5% in 1h | Page on-call |
| 4xx errors | >1% in 5min | Alert |
| 5xx errors | Any | Page on-call |
| CDN cache hit | <80% | Optimize cache policy |
| Virus scan queue | >100 pending | Scale workers |

### CloudWatch Alarms

```json
{
  "AlarmName": "HighStorageUsage",
  "MetricName": "BucketSizeBytes",
  "Namespace": "AWS/S3",
  "Statistic": "Average",
  "Period": 86400,
  "EvaluationPeriods": 1,
  "Threshold": 5497558138880,
  "ComparisonOperator": "GreaterThanThreshold"
}
```

---

## Disaster Recovery

### Cross-Region Replication (CRR)

**Source:** `mcccp-content-prod` (us-east-1)  
**Destination:** `mcccp-content-prod-replica` (eu-west-1)

**Replication Rules:**
- Replicate all objects except `uploads/temp/*`
- Preserve metadata and tags
- Replicate delete markers: No
- RTC (Replication Time Control): Enabled

### Backup Strategy

| Data Type | Frequency | Retention | Location |
|-----------|-----------|-----------|----------|
| Metadata | Continuous | Forever | DynamoDB + S3 |
| Content | Real-time replication | 100 years | Cross-region S3 |
| Access logs | Daily | 7 years | Glacier |

---

## API Examples

### Upload Operations (Multipart)

```python
import boto3
import hashlib

s3 = boto3.client('s3')
BUCKET = 'mcccp-content-prod'

def initiate_multipart_upload(tenant_id, content_id, filename, metadata):
    """Step 1: Initiate multipart upload"""
    key = f"{tenant_id}/{content_id}/{filename}"
    
    response = s3.create_multipart_upload(
        Bucket=BUCKET,
        Key=key,
        Metadata={
            'tenant-id': tenant_id,
            'content-id': content_id,
            'original-filename': filename,
            'upload-timestamp': datetime.utcnow().isoformat(),
            'virus-scan-status': 'pending'
        },
        ContentType=metadata['content_type'],
        ServerSideEncryption='AES256'
    )
    
    return response['UploadId']

def upload_part(upload_id, key, part_number, data):
    """Step 2: Upload individual part"""
    response = s3.upload_part(
        Bucket=BUCKET,
        Key=key,
        UploadId=upload_id,
        PartNumber=part_number,
        Body=data
    )
    return {
        'PartNumber': part_number,
        'ETag': response['ETag']
    }

def complete_multipart_upload(upload_id, key, parts):
    """Step 3: Complete upload"""
    response = s3.complete_multipart_upload(
        Bucket=BUCKET,
        Key=key,
        UploadId=upload_id,
        MultipartUpload={'Parts': parts}
    )
    return response['Location']

def abort_multipart_upload(upload_id, key):
    """Cancel incomplete upload"""
    s3.abort_multipart_upload(
        Bucket=BUCKET,
        Key=key,
        UploadId=upload_id
    )
```

### Download with Presigned URL

```python
def generate_download_url(tenant_id, content_id, variant=None, expiry=3600):
    """Generate secure download URL"""
    key = f"{tenant_id}/{content_id}/"
    if variant:
        key += f"variants/{variant}"
    else:
        # Get original filename from metadata
        metadata = s3.head_object(Bucket=BUCKET, Key=f"{tenant_id}/{content_id}/")
        key += metadata['Metadata']['original-filename']
    
    url = s3.generate_presigned_url(
        'get_object',
        Params={
            'Bucket': BUCKET,
            'Key': key,
            'ResponseContentDisposition': f'attachment; filename="{filename}"'
        },
        ExpiresIn=expiry
    )
    return url
```

### Content Validation

```python
def validate_content(key, expected_checksum):
    """Validate file integrity"""
    response = s3.head_object(Bucket=BUCKET, Key=key)
    
    # Verify checksum
    actual_checksum = response['Metadata'].get('checksum-sha256')
    if actual_checksum != expected_checksum:
        raise ValueError(f"Checksum mismatch: {key}")
    
    # Verify virus scan
    scan_status = response['Metadata'].get('virus-scan-status')
    if scan_status != 'clean':
        raise ValueError(f"Content not scanned or infected: {key}")
    
    return True

def check_mime_type(key, allowed_types):
    """Validate MIME type"""
    response = s3.head_object(Bucket=BUCKET, Key=key)
    content_type = response['ContentType']
    
    if content_type not in allowed_types:
        raise ValueError(f"Invalid content type: {content_type}")
    
    return content_type
```

### Virus Scanning Workflow

```python
def trigger_virus_scan(upload_id, key):
    """Trigger async virus scan"""
    # Copy to scan queue
    scan_key = f"system/virus-scans/{upload_id}.json"
    
    scan_metadata = {
        'uploadId': upload_id,
        'sourceKey': key,
        'status': 'queued',
        'queuedAt': datetime.utcnow().isoformat()
    }
    
    s3.put_object(
        Bucket=BUCKET,
        Key=scan_key,
        Body=json.dumps(scan_metadata),
        ContentType='application/json'
    )
    
    # Trigger Lambda/Step Function
    lambda_client.invoke(
        FunctionName='virus-scanner',
        Payload=json.dumps({
            'uploadId': upload_id,
            'bucket': BUCKET,
            'key': key
        })
    )

def update_scan_result(upload_id, status, findings=None):
    """Update scan result and content metadata"""
    # Update scan record
    scan_key = f"system/virus-scans/{upload_id}.json"
    scan_data = json.loads(s3.get_object(Bucket=BUCKET, Key=scan_key)['Body'].read())
    
    scan_data['status'] = status
    scan_data['completedAt'] = datetime.utcnow().isoformat()
    if findings:
        scan_data['findings'] = findings
    
    s3.put_object(
        Bucket=BUCKET,
        Key=scan_key,
        Body=json.dumps(scan_data)
    )
    
    # Update content metadata
    if status == 'clean':
        # Move from temp to final location
        pass
    elif status == 'infected':
        # Quarantine or delete
        pass
```

### Listing Content

```python
def list_tenant_content(tenant_id, prefix='', max_keys=1000):
    """List content for a tenant"""
    paginator = s3.get_paginator('list_objects_v2')
    
    content_items = []
    for page in paginator.paginate(
        Bucket=BUCKET,
        Prefix=f"{tenant_id}/{prefix}",
        MaxKeys=max_keys
    ):
        for obj in page.get('Contents', []):
            # Get metadata for each content item
            if obj['Key'].endswith('metadata.json'):
                metadata = json.loads(
                    s3.get_object(Bucket=BUCKET, Key=obj['Key'])['Body'].read()
                )
                content_items.append(metadata)
    
    return content_items
```

### Batch Operations

```python
def delete_content_batch(tenant_id, content_ids):
    """Batch delete content (soft delete - move to archive)"""
    for content_id in content_ids:
        source_prefix = f"{tenant_id}/{content_id}/"
        archive_prefix = f"archive/{tenant_id}/{content_id}/"
        
        # List all objects for this content
        response = s3.list_objects_v2(
            Bucket=BUCKET,
            Prefix=source_prefix
        )
        
        # Copy to archive
        for obj in response.get('Contents', []):
            copy_source = {'Bucket': BUCKET, 'Key': obj['Key']}
            archive_key = obj['Key'].replace(source_prefix, archive_prefix)
            
            s3.copy(
                copy_source,
                BUCKET,
                archive_key,
                ExtraArgs={
                    'Metadata': {
                        'archived-at': datetime.utcnow().isoformat(),
                        'original-key': obj['Key']
                    }
                }
            )
        
        # Delete original (only after successful copy)
        s3.delete_objects(
            Bucket=BUCKET,
            Delete={
                'Objects': [{'Key': obj['Key']} for obj in response.get('Contents', [])]
            }
        )
```

---

## Implementation Checklist

- [ ] S3 bucket provisioning with proper naming
- [ ] IAM roles and policies configured
- [ ] CORS rules applied to all buckets
- [ ] Lifecycle policies configured
- [ ] Versioning enabled on content bucket
- [ ] Cross-region replication set up
- [ ] CloudFront distribution created
- [ ] SSL/TLS certificates configured
- [ ] Logging enabled (access and CloudTrail)
- [ ] Monitoring and alerting configured
- [ ] Virus scanning Lambda deployed
- [ ] Backup and DR procedures tested
