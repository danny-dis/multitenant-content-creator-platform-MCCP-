# Entity Relationship Diagram

## Multi-Tenant Creator Platform - Database Schema

This document describes the entity relationships in the PostgreSQL database schema for the multi-tenant Android creator platform.

## Core Architecture

### Multi-Tenant Isolation
The platform uses a **tenant-per-row** isolation strategy with PostgreSQL Row-Level Security (RLS):
- Every table contains a `tenant_id` column
- RLS policies enforce data isolation at the database level
- Application context (`app.current_tenant_id`) determines data visibility
- All queries automatically filtered by tenant without application code changes

### Partitioning Strategy
Two high-volume tables use monthly range partitioning:
- **`downloads`** - Partitioned by `created_at` (monthly)
- **`audit_logs`** - Partitioned by `created_at` (monthly)

Partitions pre-created through 2026 with automatic creation functions.

---

## Entity Relationships

### 1. TENANTS
**Description**: Core tenant/creator entities - the top of the multi-tenant hierarchy

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| branding | 1:1 | tenant_branding | One tenant has one branding config |
| users | 1:N | users | One tenant has many users |
| categories | 1:N | content_categories | One tenant has many categories |
| content | 1:N | content | One tenant has many content items |
| purchases | 1:N | purchases | One tenant has many purchases |
| payments | 1:N | payments | One tenant has many payments |
| mpesa_transactions | 1:N | mpesa_transactions | One tenant has many MPesa transactions |
| downloads | 1:N | downloads | One tenant has many downloads |
| audit_logs | 1:N | audit_logs | One tenant has many audit logs |

**Key Fields**:
- `subdomain`: Unique subdomain (e.g., `creator.platform.com`)
- `storage_quota`: Storage limit in bytes
- `bandwidth_quota`: Monthly bandwidth limit in bytes
- `plan_type`: Subscription tier

---

### 2. TENANT_BRANDING
**Description**: Runtime branding and theming configuration

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many branding configs belong to one tenant |

**Key Fields**:
- `primary_color`, `secondary_color`, `accent_color`: Brand colors
- `custom_css`, `custom_js`: Custom styling and scripts
- `social_links`: JSON configuration for social media
- `app_name`, `app_description`: App store metadata

---

### 3. USERS
**Description**: Platform users belonging to specific tenants

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many users belong to one tenant |
| auth_methods | 1:N | user_auth_methods | One user has many auth methods |
| sessions | 1:N | user_sessions | One user has many sessions |
| purchases | 1:N | purchases | One user makes many purchases |
| payments | 1:N | payments | One user has many payments |
| downloads | 1:N | downloads | One user has many downloads |
| created_content | 1:N | content | One user creates many content items (as creator) |
| audit_logs | 1:N | audit_logs | One user generates many audit logs |

**Key Fields**:
- `email`: Unique per tenant
- `preferences`: JSONB user preferences
- `notification_settings`: Per-channel notification preferences
- `is_premium`: Premium subscription status
- `deleted_at`: Soft delete timestamp

---

### 4. USER_AUTH_METHODS
**Description**: Multiple authentication methods per user

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many auth methods belong to one tenant |
| user_id | N:1 | users | Many auth methods belong to one user |

**Key Fields**:
- `auth_type`: ENUM (otp, email, google, apple, facebook, phone)
- `is_primary`: Primary authentication method flag
- `oauth_token`, `oauth_refresh_token`: OAuth credentials
- `failed_attempts`: Failed login attempt counter
- `locked_until`: Account lockout timestamp

---

### 5. USER_SESSIONS
**Description**: Active user sessions for authentication tracking

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many sessions belong to one tenant |
| user_id | N:1 | users | Many sessions belong to one user |
| auth_method_id | N:1 | user_auth_methods | Many sessions use one auth method |

**Key Fields**:
- `session_token`: Unique session identifier
- `device_type`, `device_name`, `device_model`: Device information
- `ip_address`, `country_code`, `city`: Geolocation data
- `expires_at`: Session expiration timestamp
- `is_active`: Active session flag

---

### 6. CONTENT_CATEGORIES
**Description**: Hierarchical content categorization (self-referencing)

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many categories belong to one tenant |
| parent_id | N:1 | content_categories | Self-referencing hierarchy (many children → one parent) |
| content | 1:N | content | One category contains many content items |

**Key Fields**:
- `path`: LTREE column for efficient hierarchical queries
- `depth`: Level in category hierarchy
- `sort_order`: Manual sort ordering
- `content_count`: Cached count of content items

---

### 7. CONTENT
**Description**: Content items with metadata (audio, video, images, PDFs, binaries)

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many content items belong to one tenant |
| category_id | N:1 | content_categories | Many items belong to one category |
| created_by | N:1 | users | Many items created by one user |
| files | 1:N | content_files | One content item has many files |
| purchases | 1:N | purchases | One content item has many purchases |
| downloads | 1:N | downloads | One content item has many downloads |

**Key Fields**:
- `content_type`: ENUM (audio, video, image, pdf, binary, document)
- `status`: draft, published, archived, scheduled
- `visibility`: public, private, subscribers_only
- `is_free`, `price`: Pricing configuration
- `metadata`: Flexible JSONB for type-specific attributes
- `tags`: Array of searchable tags
- `seo_title`, `seo_description`, `seo_keywords`: SEO metadata

---

### 8. CONTENT_FILES
**Description**: File metadata supporting multiple files per content item

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many files belong to one tenant |
| content_id | N:1 | content | Many files belong to one content item |
| downloads | 1:N | downloads | One file has many download attempts |

**Key Fields**:
- `file_path`: Storage path (S3, GCS, Azure, or local)
- `file_size`: Size in bytes (max 2GB = 2,147,483,648 bytes)
- `checksum`: SHA-256 hash for integrity
- `variants`: JSON array of thumbnails/transcoded versions
- `upload_status`, `processing_status`: File lifecycle states
- `duration`, `width`, `height`, `bitrate`: Media-specific attributes

---

### 9. PURCHASES
**Description**: Content purchase records with access control

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many purchases belong to one tenant |
| user_id | N:1 | users | Many purchases by one user |
| content_id | N:1 | content | Many purchases for one content item |
| payments | 1:N | payments | One purchase has many payment attempts |

**Key Fields**:
- `status`: ENUM (pending, completed, failed, refunded, cancelled)
- `unit_price`, `total_amount`, `discount_amount`: Pricing breakdown
- `access_granted`, `access_granted_at`: Access control
- `access_expires_at`: Time-limited access support
- `metadata`: Flexible purchase metadata

**Constraints**:
- Unique constraint on (user_id, content_id) - one purchase per user/content

---

### 10. PAYMENTS
**Description**: Payment transaction records across multiple providers

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many payments belong to one tenant |
| user_id | N:1 | users | Many payments by one user |
| purchase_id | N:1 | purchases | Many payments for one purchase (retry logic) |
| mpesa_transaction | 1:1 | mpesa_transactions | One payment may have one MPesa record |

**Key Fields**:
- `provider`: mpesa, stripe, paypal, etc.
- `method`: card, mobile_money, bank_transfer
- `amount`, `fee_amount`, `tax_amount`, `net_amount`: Financial breakdown
- `provider_transaction_id`: External payment reference
- `provider_response`: Raw provider response
- `payment_method_last_four`, `payment_method_brand`: Tokenized card info

---

### 11. MPESA_TRANSACTIONS
**Description**: MPesa mobile money transaction details

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many transactions belong to one tenant |
| payment_id | 1:1 | payments | One transaction belongs to one payment |

**Key Fields**:
- `transaction_type`: ENUM (c2b, b2c, b2b, reversal, balance)
- `party_a`, `party_b`: MPesa shortcodes/phone numbers
- `mpesa_receipt_number`: Official Safaricom receipt
- `conversation_id`, `originator_conversation_id`: API tracking
- `phone_number`: Customer phone number
- `account_reference`, `transaction_desc`: Transaction metadata
- `callback_data`: Webhook payload from Safaricom
- `retry_count`: Failed transaction retry counter

---

### 12. DOWNLOADS
**Description**: Download tracking (partitioned table)

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many downloads belong to one tenant |
| user_id | N:1 | users | Many downloads by one user |
| content_id | N:1 | content | Many downloads of one content item |
| file_id | N:1 | content_files | Many download attempts per file |

**Key Fields**:
- `status`: ENUM (started, in_progress, completed, failed, cancelled)
- `download_method`: direct, stream, chunked
- `bytes_downloaded`, `total_bytes`, `progress_percentage`: Progress tracking
- `device_id`, `device_type`: Device identification
- `started_at`, `completed_at`, `failed_at`: Timing tracking
- `error_code`, `error_message`: Error tracking

**Partitioning**:
- Range partitioned by `created_at` (monthly)
- Primary key: (id, created_at)

---

### 13. AUDIT_LOGS
**Description**: Comprehensive audit trail (partitioned table)

| Attribute | Cardinality | Related Entity | Relationship Type |
|-----------|-------------|----------------|-------------------|
| tenant_id | N:1 | tenants | Many logs belong to one tenant |
| user_id | N:1 | users | Many logs by one user |
| session_id | N:1 | user_sessions | Many logs in one session |

**Key Fields**:
- `action`: ENUM (CREATE, READ, UPDATE, DELETE, LOGIN, LOGOUT, PURCHASE, DOWNLOAD, PAYMENT, SYSTEM)
- `resource_type`: Table name or resource type
- `resource_id`: UUID of affected resource
- `old_data`, `new_data`, `changes`: Change tracking (computed diff)
- `ip_address`, `user_agent`: Client context
- `request_id`, `request_method`, `request_path`: HTTP request context
- `severity`: debug, info, warning, error, critical
- `metadata`: Additional contextual data

**Partitioning**:
- Range partitioned by `created_at` (monthly)
- Primary key: (id, created_at)

---

## Relationship Diagram (Mermaid)

```mermaid
erDiagram
    TENANTS ||--|| TENANT_BRANDING : has
    TENANTS ||--o{ USERS : contains
    TENANTS ||--o{ CONTENT_CATEGORIES : contains
    TENANTS ||--o{ CONTENT : contains
    TENANTS ||--o{ PURCHASES : contains
    TENANTS ||--o{ PAYMENTS : contains
    TENANTS ||--o{ MPESA_TRANSACTIONS : contains
    TENANTS ||--o{ DOWNLOADS : contains
    TENANTS ||--o{ AUDIT_LOGS : contains
    
    USERS ||--o{ USER_AUTH_METHODS : has
    USERS ||--o{ USER_SESSIONS : has
    USERS ||--o{ PURCHASES : makes
    USERS ||--o{ PAYMENTS : makes
    USERS ||--o{ DOWNLOADS : performs
    USERS ||--o{ CONTENT : creates
    
    USER_SESSIONS }o--|| USER_AUTH_METHODS : uses
    USER_SESSIONS ||--o{ AUDIT_LOGS : generates
    
    CONTENT_CATEGORIES ||--o{ CONTENT : categorizes
    CONTENT_CATEGORIES ||--o{ CONTENT_CATEGORIES : parent_of
    
    CONTENT ||--o{ CONTENT_FILES : has
    CONTENT ||--o{ PURCHASES : purchased_via
    CONTENT ||--o{ DOWNLOADS : downloaded_via
    
    CONTENT_FILES ||--o{ DOWNLOADS : downloaded_as
    
    PURCHASES ||--o{ PAYMENTS : paid_via
    PURCHASES ||--|| CONTENT : for
    
    PAYMENTS ||--o| MPESA_TRANSACTIONS : mpesa_details
    
    USERS ||--o{ AUDIT_LOGS : generates
```

---

## Indexes Summary

### Performance Indexes
All foreign keys and frequently queried columns have indexes:
- Tenant-scoped indexes: `idx_[table]_tenant_id`
- User-scoped indexes: `idx_[table]_user`
- Status indexes: `idx_[table]_status`
- Composite indexes for common query patterns

### Full-Text Search
- `idx_content_slug_trgm`: Trigram index for slug search
- `idx_content_title_trgm`: Trigram index for title search

### JSONB Indexes
- GIN indexes on all JSONB columns for flexible querying:
  - `preferences`, `metadata`, `callback_data`, `changes`

### Partitioned Table Indexes
Downloads and audit_logs indexes created on parent table, automatically inherited by partitions:
- Range queries on `created_at`
- Tenant and user lookups
- Metadata GIN indexes

---

## Soft Delete Strategy

Tables with soft delete support:
- `tenants` - `deleted_at`
- `users` - `deleted_at`, `deleted_reason`
- `content_categories` - `deleted_at`
- `content` - `deleted_at`, `deleted_by`, `deleted_reason`

**Implementation**:
- Deleted records remain in database
- RLS policies filter out deleted records for most queries
- Partial indexes exclude deleted records for performance
- Audit logs record all delete operations

---

## Security Model

### Row-Level Security
Every tenant-scoped table has RLS enabled with policies:
- **Tenant Isolation**: Users only see data from their tenant
- **User Restrictions**: Users only modify their own data (unless admin)
- **Public Access**: Specific read policies for public content/branding
- **Purchase-Based Access**: Content access granted through purchases

### Application Context Variables
- `app.current_tenant_id`: Current tenant UUID
- `app.current_user_id`: Current user UUID
- `app.is_superadmin`: Super admin override flag
- `app.is_admin`: Tenant admin flag
- `app.client_ip`: Client IP for audit logging
- `app.user_agent`: Client user agent
- `app.request_id`: Request correlation ID

---

## Data Integrity

### Foreign Key Constraints
All relationships enforce referential integrity:
- Cascading deletes for tenant data removal
- SET NULL for soft delete scenarios
- Deferred constraints for complex transactions

### Check Constraints
- `chk_file_size`: Content files limited to 2GB
- `chk_content_price`: Price validation for paid content

### Unique Constraints
- Tenant subdomains and slugs
- User emails per tenant
- Session tokens
- Purchase uniqueness per user/content
- MPesa receipt numbers
