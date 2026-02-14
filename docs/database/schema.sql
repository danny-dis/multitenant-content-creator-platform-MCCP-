-- ============================================================================
-- Multi-Tenant Creator Platform - PostgreSQL Database Schema
-- ============================================================================
-- 
-- Database: creator_platform
-- Version: 1.0.0
-- Description: Complete DDL for multi-tenant Android creator platform with
--              RLS, soft deletes, partitioning, and comprehensive audit logging
--
-- ============================================================================

-- ============================================================================
-- 1. EXTENSIONS
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";  -- For text search

-- ============================================================================
-- 2. ENUMERATIONS
-- ============================================================================

-- Tenant status
CREATE TYPE tenant_status AS ENUM ('active', 'suspended', 'inactive', 'pending_setup');

-- User authentication types
CREATE TYPE auth_method_type AS ENUM ('otp', 'email', 'google', 'apple', 'facebook', 'phone');

-- Content types supported
CREATE TYPE content_type AS ENUM ('audio', 'video', 'image', 'pdf', 'binary', 'document');

-- Purchase status
CREATE TYPE purchase_status AS ENUM ('pending', 'completed', 'failed', 'refunded', 'cancelled');

-- Payment status
CREATE TYPE payment_status AS ENUM ('pending', 'processing', 'completed', 'failed', 'refunded');

-- MPesa transaction types
CREATE TYPE mpesa_transaction_type AS ENUM ('c2b', 'b2c', 'b2b', 'reversal', 'balance');

-- Download status
CREATE TYPE download_status AS ENUM ('started', 'in_progress', 'completed', 'failed', 'cancelled');

-- Audit action types
CREATE TYPE audit_action_type AS ENUM ('CREATE', 'READ', 'UPDATE', 'DELETE', 'LOGIN', 'LOGOUT', 'PURCHASE', 'DOWNLOAD', 'PAYMENT', 'SYSTEM');

-- ============================================================================
-- 3. HELPER FUNCTIONS
-- ============================================================================

-- Auto-update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

COMMENT ON FUNCTION update_updated_at_column() IS 'Trigger function to automatically update the updated_at timestamp';

-- Set tenant context for RLS
CREATE OR REPLACE FUNCTION current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_tenant_id', TRUE), '')::UUID;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

COMMENT ON FUNCTION current_tenant_id() IS 'Retrieves the current tenant ID from the session context for RLS policies';

-- Set user context for RLS
CREATE OR REPLACE FUNCTION current_user_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_user_id', TRUE), '')::UUID;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

COMMENT ON FUNCTION current_user_id() IS 'Retrieves the current user ID from the session context for RLS policies';

-- ============================================================================
-- 4. CORE TABLES
-- ============================================================================

-- -----------------------------------------------------------------------------
-- 4.1 TENANTS - Creator/tenant information
-- -----------------------------------------------------------------------------
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    subdomain VARCHAR(63) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL,
    description TEXT,
    status tenant_status DEFAULT 'pending_setup'::tenant_status NOT NULL,
    
    -- Contact information
    contact_email VARCHAR(255) NOT NULL,
    contact_phone VARCHAR(50),
    support_email VARCHAR(255),
    
    -- Business details
    business_name VARCHAR(255),
    business_registration_number VARCHAR(100),
    tax_id VARCHAR(100),
    
    -- Plan and billing
    plan_type VARCHAR(50) DEFAULT 'free',
    billing_email VARCHAR(255),
    billing_address JSONB,
    
    -- Configuration
    settings JSONB DEFAULT '{}'::JSONB,
    features_enabled JSONB DEFAULT '{}'::JSONB,
    
    -- Storage quotas (in bytes)
    storage_quota BIGINT DEFAULT 10737418240,  -- 10GB default
    storage_used BIGINT DEFAULT 0,
    bandwidth_quota BIGINT DEFAULT 107374182400,  -- 100GB default
    bandwidth_used BIGINT DEFAULT 0,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ,  -- Soft delete
    
    -- Metadata
    created_by UUID,
    setup_completed_at TIMESTAMPTZ,
    last_active_at TIMESTAMPTZ
);

-- Indexes for tenants
CREATE INDEX idx_tenants_subdomain ON tenants(subdomain);
CREATE INDEX idx_tenants_slug ON tenants(slug);
CREATE INDEX idx_tenants_status ON tenants(status) WHERE deleted_at IS NULL;
CREATE INDEX idx_tenants_deleted_at ON tenants(deleted_at) WHERE deleted_at IS NOT NULL;

-- Trigger for updated_at
CREATE TRIGGER trg_tenants_updated_at
    BEFORE UPDATE ON tenants
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE tenants IS 'Core tenant/creator table representing isolated business entities';
COMMENT ON COLUMN tenants.subdomain IS 'Unique subdomain for tenant (e.g., creator.platform.com)';
COMMENT ON COLUMN tenants.slug IS 'URL-friendly identifier for the tenant';
COMMENT ON COLUMN tenants.settings IS 'JSON configuration for tenant-specific settings';
COMMENT ON COLUMN tenants.features_enabled IS 'Feature flags for this tenant';
COMMENT ON COLUMN tenants.storage_quota IS 'Maximum storage allowed in bytes';
COMMENT ON COLUMN tenants.bandwidth_quota IS 'Maximum bandwidth allowed in bytes per month';

-- -----------------------------------------------------------------------------
-- 4.2 TENANT_BRANDING - Runtime branding configuration
-- -----------------------------------------------------------------------------
CREATE TABLE tenant_branding (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Visual identity
    primary_color VARCHAR(7) DEFAULT '#000000',
    secondary_color VARCHAR(7) DEFAULT '#FFFFFF',
    accent_color VARCHAR(7),
    
    -- Typography
    heading_font VARCHAR(100) DEFAULT 'Inter',
    body_font VARCHAR(100) DEFAULT 'Inter',
    
    -- Assets
    logo_url TEXT,
    logo_dark_url TEXT,
    favicon_url TEXT,
    app_icon_url TEXT,
    splash_screen_url TEXT,
    
    -- Custom CSS/Styles
    custom_css TEXT,
    custom_js TEXT,
    
    -- App configuration
    app_name VARCHAR(255),
    app_description TEXT,
    
    -- Social links
    social_links JSONB DEFAULT '{}'::JSONB,
    
    -- Feature toggles
    show_logo BOOLEAN DEFAULT TRUE,
    show_social_links BOOLEAN DEFAULT TRUE,
    enable_dark_mode BOOLEAN DEFAULT TRUE,
    default_theme VARCHAR(20) DEFAULT 'light',
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Indexes for tenant_branding
CREATE INDEX idx_tenant_branding_tenant_id ON tenant_branding(tenant_id);

-- Trigger for updated_at
CREATE TRIGGER trg_tenant_branding_updated_at
    BEFORE UPDATE ON tenant_branding
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE tenant_branding IS 'Runtime branding and theming configuration per tenant';
COMMENT ON COLUMN tenant_branding.primary_color IS 'Primary brand color in hex format';
COMMENT ON COLUMN tenant_branding.custom_css IS 'Custom CSS overrides for the tenant app';
COMMENT ON COLUMN tenant_branding.social_links IS 'JSON object with social media URLs';

-- -----------------------------------------------------------------------------
-- 4.3 USERS - Platform users
-- -----------------------------------------------------------------------------
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Profile
    email VARCHAR(255) NOT NULL,
    email_verified BOOLEAN DEFAULT FALSE,
    phone VARCHAR(50),
    phone_verified BOOLEAN DEFAULT FALSE,
    
    -- Personal information
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    display_name VARCHAR(255),
    avatar_url TEXT,
    bio TEXT,
    
    -- Preferences
    preferences JSONB DEFAULT '{}'::JSONB,
    notification_settings JSONB DEFAULT '{}'::JSONB,
    privacy_settings JSONB DEFAULT '{}'::JSONB,
    
    -- Account status
    is_active BOOLEAN DEFAULT TRUE,
    is_verified BOOLEAN DEFAULT FALSE,
    is_premium BOOLEAN DEFAULT FALSE,
    premium_expires_at TIMESTAMPTZ,
    
    -- Metadata
    last_login_at TIMESTAMPTZ,
    last_login_ip INET,
    login_count INTEGER DEFAULT 0,
    
    -- Soft delete
    deleted_at TIMESTAMPTZ,
    deleted_reason TEXT,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Constraints
    CONSTRAINT uq_users_email_per_tenant UNIQUE (tenant_id, email)
);

-- Indexes for users
CREATE INDEX idx_users_tenant_id ON users(tenant_id);
CREATE INDEX idx_users_email ON users(email) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_tenant_email ON users(tenant_id, email) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_active ON users(tenant_id, is_active) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_deleted_at ON users(deleted_at) WHERE deleted_at IS NOT NULL;
CREATE INDEX idx_users_preferences ON users USING GIN (preferences);

-- Trigger for updated_at
CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE users IS 'Platform users belonging to specific tenants with complete isolation';
COMMENT ON COLUMN users.tenant_id IS 'Foreign key to tenant for multi-tenant isolation';
COMMENT ON COLUMN users.preferences IS 'User preferences stored as JSONB';
COMMENT ON COLUMN users.notification_settings IS 'Notification preferences per channel';
COMMENT ON COLUMN users.privacy_settings IS 'Privacy and visibility settings';

-- -----------------------------------------------------------------------------
-- 4.4 USER_AUTH_METHODS - Authentication methods
-- -----------------------------------------------------------------------------
CREATE TABLE user_auth_methods (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    
    -- Authentication details
    auth_type auth_method_type NOT NULL,
    auth_provider VARCHAR(50),  -- e.g., 'google', 'firebase', 'custom'
    external_id VARCHAR(255),   -- ID from external provider
    
    -- Credentials (hashed/encrypted)
    password_hash VARCHAR(255),
    oauth_token TEXT,
    oauth_refresh_token TEXT,
    oauth_expires_at TIMESTAMPTZ,
    
    -- OTP specific
    otp_secret VARCHAR(255),
    otp_last_used_at TIMESTAMPTZ,
    otp_backup_codes JSONB DEFAULT '[]'::JSONB,
    
    -- Verification
    is_verified BOOLEAN DEFAULT FALSE,
    verified_at TIMESTAMPTZ,
    
    -- Status
    is_primary BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,
    last_used_at TIMESTAMPTZ,
    
    -- Security
    failed_attempts INTEGER DEFAULT 0,
    locked_until TIMESTAMPTZ,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Constraints
    CONSTRAINT uq_auth_method_per_user UNIQUE (user_id, auth_type, external_id)
);

-- Indexes for user_auth_methods
CREATE INDEX idx_user_auth_tenant_id ON user_auth_methods(tenant_id);
CREATE INDEX idx_user_auth_user_id ON user_auth_methods(user_id);
CREATE INDEX idx_user_auth_type ON user_auth_methods(auth_type);
CREATE INDEX idx_user_auth_external ON user_auth_methods(auth_provider, external_id);
CREATE INDEX idx_user_auth_active ON user_auth_methods(user_id, is_active);

-- Trigger for updated_at
CREATE TRIGGER trg_user_auth_methods_updated_at
    BEFORE UPDATE ON user_auth_methods
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE user_auth_methods IS 'Multiple authentication methods per user (OTP, email, Google, etc.)';
COMMENT ON COLUMN user_auth_methods.auth_type IS 'Type of authentication: otp, email, google, apple, facebook, phone';
COMMENT ON COLUMN user_auth_methods.is_primary IS 'Whether this is the primary authentication method';
COMMENT ON COLUMN user_auth_methods.failed_attempts IS 'Number of consecutive failed login attempts';

-- -----------------------------------------------------------------------------
-- 4.5 USER_SESSIONS - Active sessions
-- -----------------------------------------------------------------------------
CREATE TABLE user_sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    auth_method_id UUID REFERENCES user_auth_methods(id) ON DELETE SET NULL,
    
    -- Session details
    session_token VARCHAR(255) UNIQUE NOT NULL,
    refresh_token VARCHAR(255),
    device_id VARCHAR(255),
    device_type VARCHAR(50),  -- android, ios, web, etc.
    device_name VARCHAR(255),
    device_model VARCHAR(100),
    os_version VARCHAR(50),
    app_version VARCHAR(50),
    
    -- Location
    ip_address INET,
    user_agent TEXT,
    country_code VARCHAR(2),
    city VARCHAR(100),
    
    -- Session validity
    expires_at TIMESTAMPTZ NOT NULL,
    refresh_expires_at TIMESTAMPTZ,
    
    -- Status
    is_active BOOLEAN DEFAULT TRUE,
    invalidated_at TIMESTAMPTZ,
    invalidated_reason VARCHAR(50),
    
    -- Metadata
    last_activity_at TIMESTAMPTZ DEFAULT NOW(),
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Indexes for user_sessions
CREATE INDEX idx_user_sessions_tenant_id ON user_sessions(tenant_id);
CREATE INDEX idx_user_sessions_user_id ON user_sessions(user_id);
CREATE INDEX idx_user_sessions_token ON user_sessions(session_token);
CREATE INDEX idx_user_sessions_active ON user_sessions(user_id, is_active) WHERE is_active = TRUE;
CREATE INDEX idx_user_sessions_expires ON user_sessions(expires_at);
CREATE INDEX idx_user_sessions_device ON user_sessions(device_id) WHERE device_id IS NOT NULL;

-- Trigger for updated_at
CREATE TRIGGER trg_user_sessions_updated_at
    BEFORE UPDATE ON user_sessions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE user_sessions IS 'Active user sessions for authentication tracking and management';
COMMENT ON COLUMN user_sessions.session_token IS 'Unique session identifier token';
COMMENT ON COLUMN user_sessions.device_type IS 'Type of device: android, ios, web, etc.';
COMMENT ON COLUMN user_sessions.last_activity_at IS 'Last recorded activity timestamp for session';

-- -----------------------------------------------------------------------------
-- 4.6 CONTENT_CATEGORIES - Content categorization
-- -----------------------------------------------------------------------------
CREATE TABLE content_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    
    -- Category details
    name VARCHAR(255) NOT NULL,
    slug VARCHAR(255) NOT NULL,
    description TEXT,
    
    -- Hierarchy
    parent_id UUID REFERENCES content_categories(id) ON DELETE SET NULL,
    depth INTEGER DEFAULT 0,
    path LTREE,  -- For hierarchical queries
    
    -- Display
    sort_order INTEGER DEFAULT 0,
    icon_url TEXT,
    cover_image_url TEXT,
    
    -- Visibility
    is_active BOOLEAN DEFAULT TRUE,
    is_featured BOOLEAN DEFAULT FALSE,
    
    -- Metadata
    content_count INTEGER DEFAULT 0,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ,
    
    -- Constraints
    CONSTRAINT uq_category_slug_per_tenant UNIQUE (tenant_id, slug)
);

-- Indexes for content_categories
CREATE INDEX idx_content_categories_tenant_id ON content_categories(tenant_id);
CREATE INDEX idx_content_categories_parent ON content_categories(parent_id);
CREATE INDEX idx_content_categories_path ON content_categories USING GIST (path);
CREATE INDEX idx_content_categories_active ON content_categories(tenant_id, is_active) WHERE deleted_at IS NULL;

-- Trigger for updated_at
CREATE TRIGGER trg_content_categories_updated_at
    BEFORE UPDATE ON content_categories
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE content_categories IS 'Hierarchical content categorization per tenant';
COMMENT ON COLUMN content_categories.path IS 'LTREE path for efficient hierarchical queries';
COMMENT ON COLUMN content_categories.depth IS 'Depth level in the category hierarchy';

-- -----------------------------------------------------------------------------
-- 4.7 CONTENT - Content metadata
-- -----------------------------------------------------------------------------
CREATE TABLE content (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    category_id UUID REFERENCES content_categories(id) ON DELETE SET NULL,
    
    -- Basic info
    title VARCHAR(500) NOT NULL,
    slug VARCHAR(500) NOT NULL,
    description TEXT,
    summary TEXT,
    
    -- Content type and status
    content_type content_type NOT NULL,
    status VARCHAR(50) DEFAULT 'draft',  -- draft, published, archived, scheduled
    visibility VARCHAR(20) DEFAULT 'public',  -- public, private, subscribers_only
    
    -- Publishing
    published_at TIMESTAMPTZ,
    scheduled_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ,
    
    -- Pricing
    is_free BOOLEAN DEFAULT TRUE,
    price DECIMAL(10, 2),
    currency VARCHAR(3) DEFAULT 'USD',
    compare_at_price DECIMAL(10, 2),
    
    -- Engagement
    view_count INTEGER DEFAULT 0,
    like_count INTEGER DEFAULT 0,
    share_count INTEGER DEFAULT 0,
    comment_count INTEGER DEFAULT 0,
    download_count INTEGER DEFAULT 0,
    purchase_count INTEGER DEFAULT 0,
    rating_average DECIMAL(3, 2),
    rating_count INTEGER DEFAULT 0,
    
    -- Media
    thumbnail_url TEXT,
    preview_url TEXT,
    preview_duration INTEGER,  -- in seconds
    
    -- Metadata
    tags TEXT[],
    metadata JSONB DEFAULT '{}'::JSONB,
    seo_title VARCHAR(255),
    seo_description TEXT,
    seo_keywords TEXT[],
    
    -- Access control
    allowed_countries VARCHAR(2)[],
    blocked_countries VARCHAR(2)[],
    minimum_age INTEGER,
    
    -- Soft delete
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES users(id) ON DELETE SET NULL,
    deleted_reason TEXT,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    
    -- Constraints
    CONSTRAINT uq_content_slug_per_tenant UNIQUE (tenant_id, slug),
    CONSTRAINT chk_content_price CHECK (price >= 0 OR is_free = TRUE)
);

-- Indexes for content
CREATE INDEX idx_content_tenant_id ON content(tenant_id);
CREATE INDEX idx_content_category ON content(category_id);
CREATE INDEX idx_content_status ON content(tenant_id, status) WHERE deleted_at IS NULL;
CREATE INDEX idx_content_published ON content(tenant_id, published_at) WHERE status = 'published' AND deleted_at IS NULL;
CREATE INDEX idx_content_type ON content(content_type);
CREATE INDEX idx_content_free ON content(tenant_id, is_free) WHERE is_free = TRUE AND deleted_at IS NULL;
CREATE INDEX idx_content_price ON content(price) WHERE is_free = FALSE AND deleted_at IS NULL;
CREATE INDEX idx_content_tags ON content USING GIN (tags);
CREATE INDEX idx_content_metadata ON content USING GIN (metadata);
CREATE INDEX idx_content_slug_trgm ON content USING GIN (slug gin_trgm_ops);
CREATE INDEX idx_content_title_trgm ON content USING GIN (title gin_trgm_ops);
CREATE INDEX idx_content_deleted_at ON content(deleted_at) WHERE deleted_at IS NOT NULL;

-- Trigger for updated_at
CREATE TRIGGER trg_content_updated_at
    BEFORE UPDATE ON content
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE content IS 'Content items (audio, video, images, PDFs, binaries) with metadata';
COMMENT ON COLUMN content.content_type IS 'Type: audio, video, image, pdf, binary, document';
COMMENT ON COLUMN content.visibility IS 'Access level: public, private, subscribers_only';
COMMENT ON COLUMN content.metadata IS 'Flexible JSONB for content-specific attributes';
COMMENT ON COLUMN content.tags IS 'Array of searchable tags';

-- -----------------------------------------------------------------------------
-- 4.8 CONTENT_FILES - File metadata
-- -----------------------------------------------------------------------------
CREATE TABLE content_files (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    content_id UUID NOT NULL REFERENCES content(id) ON DELETE CASCADE,
    
    -- File details
    file_name VARCHAR(500) NOT NULL,
    original_name VARCHAR(500),
    file_path TEXT NOT NULL,
    storage_provider VARCHAR(50) DEFAULT 's3',  -- s3, gcs, azure, local
    storage_bucket VARCHAR(255),
    storage_region VARCHAR(50),
    
    -- File properties
    file_type content_type NOT NULL,
    mime_type VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL,  -- in bytes (supports up to 2GB = 2147483648 bytes)
    checksum VARCHAR(64),  -- SHA-256 hash
    
    -- Media specific
    duration INTEGER,  -- in seconds (for audio/video)
    width INTEGER,     -- in pixels (for images/video)
    height INTEGER,    -- in pixels (for images/video)
    bitrate INTEGER,   -- in kbps (for audio/video)
    codec VARCHAR(50),
    
    -- Variants (thumbnails, transcoded versions)
    variants JSONB DEFAULT '[]'::JSONB,  -- Array of variant objects
    
    -- Status
    upload_status VARCHAR(50) DEFAULT 'pending',  -- pending, uploading, completed, failed
    processing_status VARCHAR(50) DEFAULT 'pending',  -- pending, processing, completed, failed
    
    -- Access
    is_primary BOOLEAN DEFAULT FALSE,
    is_downloadable BOOLEAN DEFAULT TRUE,
    access_url TEXT,  -- Temporary URL for access
    access_url_expires_at TIMESTAMPTZ,
    
    -- Timestamps
    uploaded_at TIMESTAMPTZ,
    processed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Constraints
    CONSTRAINT chk_file_size CHECK (file_size > 0 AND file_size <= 2147483648)  -- Max 2GB
);

-- Indexes for content_files
CREATE INDEX idx_content_files_tenant_id ON content_files(tenant_id);
CREATE INDEX idx_content_files_content ON content_files(content_id);
CREATE INDEX idx_content_files_primary ON content_files(content_id, is_primary) WHERE is_primary = TRUE;
CREATE INDEX idx_content_files_type ON content_files(file_type);
CREATE INDEX idx_content_files_upload_status ON content_files(upload_status);
CREATE INDEX idx_content_files_processing ON content_files(processing_status);
CREATE INDEX idx_content_files_size ON content_files(file_size);

-- Trigger for updated_at
CREATE TRIGGER trg_content_files_updated_at
    BEFORE UPDATE ON content_files
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE content_files IS 'File metadata supporting multiple files per content item';
COMMENT ON COLUMN content_files.file_size IS 'File size in bytes (maximum 2GB = 2147483648 bytes)';
COMMENT ON COLUMN content_files.variants IS 'JSON array of file variants (thumbnails, formats, qualities)';
COMMENT ON COLUMN content_files.checksum IS 'SHA-256 checksum for integrity verification';

-- -----------------------------------------------------------------------------
-- 4.9 PURCHASES - Purchase records
-- -----------------------------------------------------------------------------
CREATE TABLE purchases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    content_id UUID NOT NULL REFERENCES content(id) ON DELETE CASCADE,
    
    -- Purchase details
    status purchase_status DEFAULT 'pending'::purchase_status NOT NULL,
    quantity INTEGER DEFAULT 1,
    unit_price DECIMAL(10, 2) NOT NULL,
    total_amount DECIMAL(10, 2) NOT NULL,
    currency VARCHAR(3) DEFAULT 'USD' NOT NULL,
    discount_amount DECIMAL(10, 2) DEFAULT 0,
    discount_code VARCHAR(100),
    
    -- Timestamps
    completed_at TIMESTAMPTZ,
    refunded_at TIMESTAMPTZ,
    refund_amount DECIMAL(10, 2),
    refund_reason TEXT,
    
    -- Access
    access_granted BOOLEAN DEFAULT FALSE,
    access_granted_at TIMESTAMPTZ,
    access_expires_at TIMESTAMPTZ,
    
    -- Metadata
    metadata JSONB DEFAULT '{}'::JSONB,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Constraints
    CONSTRAINT uq_user_content_purchase UNIQUE (user_id, content_id) 
        DEFERRABLE INITIALLY DEFERRED
);

-- Indexes for purchases
CREATE INDEX idx_purchases_tenant_id ON purchases(tenant_id);
CREATE INDEX idx_purchases_user ON purchases(user_id);
CREATE INDEX idx_purchases_content ON purchases(content_id);
CREATE INDEX idx_purchases_status ON purchases(tenant_id, status);
CREATE INDEX idx_purchases_completed ON purchases(tenant_id, completed_at) WHERE status = 'completed';
CREATE INDEX idx_purchases_user_content ON purchases(user_id, content_id, status);
CREATE INDEX idx_purchases_metadata ON purchases USING GIN (metadata);

-- Trigger for updated_at
CREATE TRIGGER trg_purchases_updated_at
    BEFORE UPDATE ON purchases
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE purchases IS 'Content purchase records with access control';
COMMENT ON COLUMN purchases.status IS 'Purchase status: pending, completed, failed, refunded, cancelled';
COMMENT ON COLUMN purchases.access_granted IS 'Whether user has been granted access to the content';
COMMENT ON COLUMN purchases.access_expires_at IS 'When access to purchased content expires (NULL for permanent)';

-- -----------------------------------------------------------------------------
-- 4.10 PAYMENTS - Payment transactions
-- -----------------------------------------------------------------------------
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    purchase_id UUID REFERENCES purchases(id) ON DELETE SET NULL,
    
    -- Payment details
    status payment_status DEFAULT 'pending'::payment_status NOT NULL,
    provider VARCHAR(50) NOT NULL,  -- mpesa, stripe, paypal, etc.
    method VARCHAR(50),  -- card, mobile_money, bank_transfer, etc.
    
    -- Amounts
    amount DECIMAL(10, 2) NOT NULL,
    currency VARCHAR(3) DEFAULT 'USD' NOT NULL,
    fee_amount DECIMAL(10, 2) DEFAULT 0,
    tax_amount DECIMAL(10, 2) DEFAULT 0,
    net_amount DECIMAL(10, 2),
    
    -- Provider details
    provider_transaction_id VARCHAR(255),
    provider_response JSONB,
    
    -- Card/Payment method details (tokenized)
    payment_method_id VARCHAR(255),
    payment_method_last_four VARCHAR(4),
    payment_method_brand VARCHAR(50),
    payment_method_exp_month INTEGER,
    payment_method_exp_year INTEGER,
    
    -- Status tracking
    processed_at TIMESTAMPTZ,
    failed_at TIMESTAMPTZ,
    failure_reason TEXT,
    failure_code VARCHAR(100),
    
    -- Refund details
    refunded_at TIMESTAMPTZ,
    refund_transaction_id VARCHAR(255),
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Metadata
    metadata JSONB DEFAULT '{}'::JSONB
);

-- Indexes for payments
CREATE INDEX idx_payments_tenant_id ON payments(tenant_id);
CREATE INDEX idx_payments_user ON payments(user_id);
CREATE INDEX idx_payments_purchase ON payments(purchase_id);
CREATE INDEX idx_payments_status ON payments(tenant_id, status);
CREATE INDEX idx_payments_provider_tx ON payments(provider_transaction_id);
CREATE INDEX idx_payments_created ON payments(created_at);
CREATE INDEX idx_payments_metadata ON payments USING GIN (metadata);

-- Trigger for updated_at
CREATE TRIGGER trg_payments_updated_at
    BEFORE UPDATE ON payments
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE payments IS 'Payment transaction records across multiple providers';
COMMENT ON COLUMN payments.provider IS 'Payment provider: mpesa, stripe, paypal, etc.';
COMMENT ON COLUMN payments.provider_response IS 'Raw response from payment provider';
COMMENT ON COLUMN payments.net_amount IS 'Amount after fees and taxes';

-- -----------------------------------------------------------------------------
-- 4.11 MPESA_TRANSACTIONS - MPesa-specific transaction data
-- -----------------------------------------------------------------------------
CREATE TABLE mpesa_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    payment_id UUID REFERENCES payments(id) ON DELETE SET NULL,
    
    -- MPesa specific fields
    transaction_type mpesa_transaction_type NOT NULL,
    
    -- Party details
    party_a VARCHAR(50) NOT NULL,  -- Shortcode or phone number
    party_b VARCHAR(50),  -- Counterparty phone number or shortcode
    
    -- Transaction details
    mpesa_receipt_number VARCHAR(100) UNIQUE,
    conversation_id VARCHAR(100),
    originator_conversation_id VARCHAR(100),
    
    -- Phone numbers
    phone_number VARCHAR(20) NOT NULL,
    account_reference VARCHAR(100),
    transaction_desc TEXT,
    
    -- Amounts
    amount DECIMAL(10, 2) NOT NULL,
    balance DECIMAL(10, 2),
    
    -- Timestamps from MPesa
    transaction_time TIMESTAMPTZ,
    
    -- Status
    result_code VARCHAR(10),
    result_desc TEXT,
    status VARCHAR(50) DEFAULT 'pending',
    
    -- Callback data
    callback_data JSONB,
    raw_request JSONB,
    raw_response JSONB,
    
    -- Retry logic
    retry_count INTEGER DEFAULT 0,
    last_retry_at TIMESTAMPTZ,
    
    -- Timestamps
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    completed_at TIMESTAMPTZ
);

-- Indexes for mpesa_transactions
CREATE INDEX idx_mpesa_tenant_id ON mpesa_transactions(tenant_id);
CREATE INDEX idx_mpesa_payment ON mpesa_transactions(payment_id);
CREATE INDEX idx_mpesa_receipt ON mpesa_transactions(mpesa_receipt_number);
CREATE INDEX idx_mpesa_phone ON mpesa_transactions(phone_number);
CREATE INDEX idx_mpesa_status ON mpesa_transactions(tenant_id, status);
CREATE INDEX idx_mpesa_conversation ON mpesa_transactions(conversation_id);
CREATE INDEX idx_mpesa_created ON mpesa_transactions(created_at);
CREATE INDEX idx_mpesa_callback ON mpesa_transactions USING GIN (callback_data);

-- Trigger for updated_at
CREATE TRIGGER trg_mpesa_transactions_updated_at
    BEFORE UPDATE ON mpesa_transactions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

COMMENT ON TABLE mpesa_transactions IS 'MPesa mobile money transaction details with Safaricom integration';
COMMENT ON COLUMN mpesa_transactions.transaction_type IS 'C2B (Customer to Business), B2C (Business to Customer), etc.';
COMMENT ON COLUMN mpesa_transactions.mpesa_receipt_number IS 'Official MPesa receipt number';
COMMENT ON COLUMN mpesa_transactions.callback_data IS 'Data received from MPesa callback/webhook';
COMMENT ON COLUMN mpesa_transactions.raw_request IS 'Original request sent to MPesa API';

-- -----------------------------------------------------------------------------
-- 4.12 DOWNLOADS - Download history (Partitioned table)
-- -----------------------------------------------------------------------------
CREATE TABLE downloads (
    id UUID DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL,
    user_id UUID NOT NULL,
    content_id UUID NOT NULL,
    file_id UUID NOT NULL,
    
    -- Download details
    status download_status DEFAULT 'started'::download_status NOT NULL,
    download_method VARCHAR(50) DEFAULT 'direct',  -- direct, stream, chunked
    
    -- Progress
    bytes_downloaded BIGINT DEFAULT 0,
    total_bytes BIGINT,
    progress_percentage DECIMAL(5, 2),
    
    -- Device/Client info
    device_id VARCHAR(255),
    device_type VARCHAR(50),
    app_version VARCHAR(50),
    ip_address INET,
    user_agent TEXT,
    
    -- Timestamps
    started_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    completed_at TIMESTAMPTZ,
    failed_at TIMESTAMPTZ,
    
    -- Error tracking
    error_code VARCHAR(100),
    error_message TEXT,
    
    -- Metadata
    metadata JSONB DEFAULT '{}'::JSONB,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Primary key includes partition key
    PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

-- Create partitions (monthly for 2 years)
CREATE TABLE downloads_y2024m01 PARTITION OF downloads
    FOR VALUES FROM ('2024-01-01') TO ('2024-02-01');
CREATE TABLE downloads_y2024m02 PARTITION OF downloads
    FOR VALUES FROM ('2024-02-01') TO ('2024-03-01');
CREATE TABLE downloads_y2024m03 PARTITION OF downloads
    FOR VALUES FROM ('2024-03-01') TO ('2024-04-01');
CREATE TABLE downloads_y2024m04 PARTITION OF downloads
    FOR VALUES FROM ('2024-04-01') TO ('2024-05-01');
CREATE TABLE downloads_y2024m05 PARTITION OF downloads
    FOR VALUES FROM ('2024-05-01') TO ('2024-06-01');
CREATE TABLE downloads_y2024m06 PARTITION OF downloads
    FOR VALUES FROM ('2024-06-01') TO ('2024-07-01');
CREATE TABLE downloads_y2024m07 PARTITION OF downloads
    FOR VALUES FROM ('2024-07-01') TO ('2024-08-01');
CREATE TABLE downloads_y2024m08 PARTITION OF downloads
    FOR VALUES FROM ('2024-08-01') TO ('2024-09-01');
CREATE TABLE downloads_y2024m09 PARTITION OF downloads
    FOR VALUES FROM ('2024-09-01') TO ('2024-10-01');
CREATE TABLE downloads_y2024m10 PARTITION OF downloads
    FOR VALUES FROM ('2024-10-01') TO ('2024-11-01');
CREATE TABLE downloads_y2024m11 PARTITION OF downloads
    FOR VALUES FROM ('2024-11-01') TO ('2024-12-01');
CREATE TABLE downloads_y2024m12 PARTITION OF downloads
    FOR VALUES FROM ('2024-12-01') TO ('2025-01-01');

CREATE TABLE downloads_y2025m01 PARTITION OF downloads
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
CREATE TABLE downloads_y2025m02 PARTITION OF downloads
    FOR VALUES FROM ('2025-02-01') TO ('2025-03-01');
CREATE TABLE downloads_y2025m03 PARTITION OF downloads
    FOR VALUES FROM ('2025-03-01') TO ('2025-04-01');
CREATE TABLE downloads_y2025m04 PARTITION OF downloads
    FOR VALUES FROM ('2025-04-01') TO ('2025-05-01');
CREATE TABLE downloads_y2025m05 PARTITION OF downloads
    FOR VALUES FROM ('2025-05-01') TO ('2025-06-01');
CREATE TABLE downloads_y2025m06 PARTITION OF downloads
    FOR VALUES FROM ('2025-06-01') TO ('2025-07-01');
CREATE TABLE downloads_y2025m07 PARTITION OF downloads
    FOR VALUES FROM ('2025-07-01') TO ('2025-08-01');
CREATE TABLE downloads_y2025m08 PARTITION OF downloads
    FOR VALUES FROM ('2025-08-01') TO ('2025-09-01');
CREATE TABLE downloads_y2025m09 PARTITION OF downloads
    FOR VALUES FROM ('2025-09-01') TO ('2025-10-01');
CREATE TABLE downloads_y2025m10 PARTITION OF downloads
    FOR VALUES FROM ('2025-10-01') TO ('2025-11-01');
CREATE TABLE downloads_y2025m11 PARTITION OF downloads
    FOR VALUES FROM ('2025-11-01') TO ('2025-12-01');
CREATE TABLE downloads_y2025m12 PARTITION OF downloads
    FOR VALUES FROM ('2025-12-01') TO ('2026-01-01');

CREATE TABLE downloads_y2026m01 PARTITION OF downloads
    FOR VALUES FROM ('2026-01-01') TO ('2026-02-01');
CREATE TABLE downloads_y2026m02 PARTITION OF downloads
    FOR VALUES FROM ('2026-02-01') TO ('2026-03-01');
CREATE TABLE downloads_y2026m03 PARTITION OF downloads
    FOR VALUES FROM ('2026-03-01') TO ('2026-04-01');
CREATE TABLE downloads_y2026m04 PARTITION OF downloads
    FOR VALUES FROM ('2026-04-01') TO ('2026-05-01');
CREATE TABLE downloads_y2026m05 PARTITION OF downloads
    FOR VALUES FROM ('2026-05-01') TO ('2026-06-01');
CREATE TABLE downloads_y2026m06 PARTITION OF downloads
    FOR VALUES FROM ('2026-06-01') TO ('2026-07-01');

-- Default partition for overflow
CREATE TABLE downloads_default PARTITION OF downloads DEFAULT;

-- Indexes for downloads (must be created on parent and apply to partitions)
CREATE INDEX idx_downloads_tenant_id ON downloads(tenant_id);
CREATE INDEX idx_downloads_user ON downloads(user_id);
CREATE INDEX idx_downloads_content ON downloads(content_id);
CREATE INDEX idx_downloads_file ON downloads(file_id);
CREATE INDEX idx_downloads_status ON downloads(tenant_id, status);
CREATE INDEX idx_downloads_completed ON downloads(tenant_id, completed_at) WHERE status = 'completed';
CREATE INDEX idx_downloads_device ON downloads(device_id);
CREATE INDEX idx_downloads_created ON downloads(created_at);
CREATE INDEX idx_downloads_metadata ON downloads USING GIN (metadata);

-- Foreign keys (must be added separately for partitioned tables)
ALTER TABLE downloads ADD CONSTRAINT fk_downloads_tenant
    FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE;
ALTER TABLE downloads ADD CONSTRAINT fk_downloads_user
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE;
ALTER TABLE downloads ADD CONSTRAINT fk_downloads_content
    FOREIGN KEY (content_id) REFERENCES content(id) ON DELETE CASCADE;
ALTER TABLE downloads ADD CONSTRAINT fk_downloads_file
    FOREIGN KEY (file_id) REFERENCES content_files(id) ON DELETE CASCADE;

COMMENT ON TABLE downloads IS 'Download tracking with monthly partitioning for scalability';
COMMENT ON COLUMN downloads.status IS 'Download status: started, in_progress, completed, failed, cancelled';
COMMENT ON COLUMN downloads.bytes_downloaded IS 'Number of bytes successfully downloaded';
COMMENT ON COLUMN downloads.progress_percentage IS 'Download progress (0-100)';

-- Function to create new download partitions automatically
CREATE OR REPLACE FUNCTION create_download_partition()
RETURNS void AS $$
DECLARE
    partition_date DATE;
    partition_name TEXT;
    start_date DATE;
    end_date DATE;
BEGIN
    -- Create partition for next month
    partition_date := DATE_TRUNC('month', NOW() + INTERVAL '1 month');
    partition_name := 'downloads_y' || TO_CHAR(partition_date, 'YYYY') || 'm' || TO_CHAR(partition_date, 'MM');
    start_date := partition_date;
    end_date := partition_date + INTERVAL '1 month';
    
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS %I PARTITION OF downloads FOR VALUES FROM (%L) TO (%L)',
        partition_name,
        start_date,
        end_date
    );
END;
$$ LANGUAGE plpgsql;

-- -----------------------------------------------------------------------------
-- 4.13 AUDIT_LOGS - Audit trail (Partitioned table)
-- -----------------------------------------------------------------------------
CREATE TABLE audit_logs (
    id UUID DEFAULT uuid_generate_v4(),
    tenant_id UUID NOT NULL,
    
    -- Actor information
    user_id UUID,
    user_email VARCHAR(255),
    user_type VARCHAR(50) DEFAULT 'user',  -- user, system, admin, api
    
    -- Action details
    action audit_action_type NOT NULL,
    resource_type VARCHAR(100) NOT NULL,  -- table name or resource type
    resource_id UUID,
    
    -- Change tracking
    old_data JSONB,
    new_data JSONB,
    changes JSONB,  -- Computed diff
    
    -- Request context
    ip_address INET,
    user_agent TEXT,
    session_id UUID,
    request_id VARCHAR(100),
    request_method VARCHAR(10),
    request_path TEXT,
    
    -- Additional context
    metadata JSONB DEFAULT '{}'::JSONB,
    description TEXT,
    
    -- Severity
    severity VARCHAR(20) DEFAULT 'info',  -- debug, info, warning, error, critical
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    
    -- Primary key includes partition key
    PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

-- Create partitions (monthly for 2 years)
CREATE TABLE audit_logs_y2024m01 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-01-01') TO ('2024-02-01');
CREATE TABLE audit_logs_y2024m02 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-02-01') TO ('2024-03-01');
CREATE TABLE audit_logs_y2024m03 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-03-01') TO ('2024-04-01');
CREATE TABLE audit_logs_y2024m04 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-04-01') TO ('2024-05-01');
CREATE TABLE audit_logs_y2024m05 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-05-01') TO ('2024-06-01');
CREATE TABLE audit_logs_y2024m06 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-06-01') TO ('2024-07-01');
CREATE TABLE audit_logs_y2024m07 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-07-01') TO ('2024-08-01');
CREATE TABLE audit_logs_y2024m08 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-08-01') TO ('2024-09-01');
CREATE TABLE audit_logs_y2024m09 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-09-01') TO ('2024-10-01');
CREATE TABLE audit_logs_y2024m10 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-10-01') TO ('2024-11-01');
CREATE TABLE audit_logs_y2024m11 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-11-01') TO ('2024-12-01');
CREATE TABLE audit_logs_y2024m12 PARTITION OF audit_logs
    FOR VALUES FROM ('2024-12-01') TO ('2025-01-01');

CREATE TABLE audit_logs_y2025m01 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
CREATE TABLE audit_logs_y2025m02 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-02-01') TO ('2025-03-01');
CREATE TABLE audit_logs_y2025m03 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-03-01') TO ('2025-04-01');
CREATE TABLE audit_logs_y2025m04 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-04-01') TO ('2025-05-01');
CREATE TABLE audit_logs_y2025m05 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-05-01') TO ('2025-06-01');
CREATE TABLE audit_logs_y2025m06 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-06-01') TO ('2025-07-01');
CREATE TABLE audit_logs_y2025m07 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-07-01') TO ('2025-08-01');
CREATE TABLE audit_logs_y2025m08 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-08-01') TO ('2025-09-01');
CREATE TABLE audit_logs_y2025m09 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-09-01') TO ('2025-10-01');
CREATE TABLE audit_logs_y2025m10 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-10-01') TO ('2025-11-01');
CREATE TABLE audit_logs_y2025m11 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-11-01') TO ('2025-12-01');
CREATE TABLE audit_logs_y2025m12 PARTITION OF audit_logs
    FOR VALUES FROM ('2025-12-01') TO ('2026-01-01');

CREATE TABLE audit_logs_y2026m01 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-01-01') TO ('2026-02-01');
CREATE TABLE audit_logs_y2026m02 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-02-01') TO ('2026-03-01');
CREATE TABLE audit_logs_y2026m03 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-03-01') TO ('2026-04-01');
CREATE TABLE audit_logs_y2026m04 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-04-01') TO ('2026-05-01');
CREATE TABLE audit_logs_y2026m05 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-05-01') TO ('2026-06-01');
CREATE TABLE audit_logs_y2026m06 PARTITION OF audit_logs
    FOR VALUES FROM ('2026-06-01') TO ('2026-07-01');

-- Default partition for overflow
CREATE TABLE audit_logs_default PARTITION OF audit_logs DEFAULT;

-- Indexes for audit_logs
CREATE INDEX idx_audit_logs_tenant_id ON audit_logs(tenant_id);
CREATE INDEX idx_audit_logs_user ON audit_logs(user_id);
CREATE INDEX idx_audit_logs_action ON audit_logs(tenant_id, action);
CREATE INDEX idx_audit_logs_resource ON audit_logs(resource_type, resource_id);
CREATE INDEX idx_audit_logs_created ON audit_logs(created_at);
CREATE INDEX idx_audit_logs_severity ON audit_logs(severity);
CREATE INDEX idx_audit_logs_session ON audit_logs(session_id);
CREATE INDEX idx_audit_logs_metadata ON audit_logs USING GIN (metadata);

-- Foreign keys for audit_logs
ALTER TABLE audit_logs ADD CONSTRAINT fk_audit_logs_tenant
    FOREIGN KEY (tenant_id) REFERENCES tenants(id) ON DELETE CASCADE;
ALTER TABLE audit_logs ADD CONSTRAINT fk_audit_logs_user
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE audit_logs ADD CONSTRAINT fk_audit_logs_session
    FOREIGN KEY (session_id) REFERENCES user_sessions(id) ON DELETE SET NULL;

COMMENT ON TABLE audit_logs IS 'Comprehensive audit trail with monthly partitioning';
COMMENT ON COLUMN audit_logs.action IS 'Type of action: CREATE, READ, UPDATE, DELETE, LOGIN, etc.';
COMMENT ON COLUMN audit_logs.changes IS 'Computed diff between old and new data';
COMMENT ON COLUMN audit_logs.severity IS 'Log severity level for filtering';

-- Function to create new audit log partitions automatically
CREATE OR REPLACE FUNCTION create_audit_partition()
RETURNS void AS $$
DECLARE
    partition_date DATE;
    partition_name TEXT;
    start_date DATE;
    end_date DATE;
BEGIN
    partition_date := DATE_TRUNC('month', NOW() + INTERVAL '1 month');
    partition_name := 'audit_logs_y' || TO_CHAR(partition_date, 'YYYY') || 'm' || TO_CHAR(partition_date, 'MM');
    start_date := partition_date;
    end_date := partition_date + INTERVAL '1 month';
    
    EXECUTE format(
        'CREATE TABLE IF NOT EXISTS %I PARTITION OF audit_logs FOR VALUES FROM (%L) TO (%L)',
        partition_name,
        start_date,
        end_date
    );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- 5. ROW-LEVEL SECURITY POLICIES
-- ============================================================================

-- Enable RLS on all tenant-scoped tables
ALTER TABLE tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant_branding ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_auth_methods ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE content_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE content ENABLE ROW LEVEL SECURITY;
ALTER TABLE content_files ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE mpesa_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE downloads ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 5.1 TENANTS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY tenant_isolation ON tenants
    FOR ALL
    USING (
        id = current_tenant_id() OR 
        current_setting('app.is_superadmin', TRUE)::boolean = TRUE
    );

COMMENT ON POLICY tenant_isolation ON tenants IS 'Users can only access their own tenant data';

-- -----------------------------------------------------------------------------
-- 5.2 TENANT_BRANDING - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY tenant_branding_isolation ON tenant_branding
    FOR ALL
    USING (
        tenant_id = current_tenant_id() OR 
        current_setting('app.is_superadmin', TRUE)::boolean = TRUE
    );

-- Allow public read access to branding for app initialization
CREATE POLICY tenant_branding_public_read ON tenant_branding
    FOR SELECT
    USING (TRUE);

-- -----------------------------------------------------------------------------
-- 5.3 USERS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY users_isolation ON users
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- Users can view other users in same tenant (for social features)
CREATE POLICY users_view_tenant ON users
    FOR SELECT
    USING (
        tenant_id = current_tenant_id() AND 
        deleted_at IS NULL
    );

-- -----------------------------------------------------------------------------
-- 5.4 USER_AUTH_METHODS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY user_auth_isolation ON user_auth_methods
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            user_id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.5 USER_SESSIONS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY user_sessions_isolation ON user_sessions
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            user_id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.6 CONTENT_CATEGORIES - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY content_categories_isolation ON content_categories
    FOR ALL
    USING (
        tenant_id = current_tenant_id() OR 
        current_setting('app.is_superadmin', TRUE)::boolean = TRUE
    );

-- Public read access to active categories
CREATE POLICY content_categories_public_read ON content_categories
    FOR SELECT
    USING (
        is_active = TRUE AND 
        deleted_at IS NULL
    );

-- -----------------------------------------------------------------------------
-- 5.7 CONTENT - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY content_isolation ON content
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            created_by = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- Public read access to published content
CREATE POLICY content_public_read ON content
    FOR SELECT
    USING (
        status = 'published' AND 
        visibility IN ('public', 'subscribers_only') AND 
        deleted_at IS NULL AND
        (published_at IS NULL OR published_at <= NOW()) AND
        (expires_at IS NULL OR expires_at > NOW())
    );

-- Purchased content access
CREATE POLICY content_purchased_read ON content
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM purchases 
            WHERE purchases.content_id = content.id 
            AND purchases.user_id = current_user_id()
            AND purchases.status = 'completed'
            AND (purchases.access_expires_at IS NULL OR purchases.access_expires_at > NOW())
        )
    );

-- -----------------------------------------------------------------------------
-- 5.8 CONTENT_FILES - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY content_files_isolation ON content_files
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- Access based on content visibility and purchase
CREATE POLICY content_files_access ON content_files
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM content c
            WHERE c.id = content_files.content_id
            AND c.status = 'published'
            AND c.deleted_at IS NULL
            AND (
                c.is_free = TRUE OR
                c.visibility = 'public' OR
                EXISTS (
                    SELECT 1 FROM purchases p
                    WHERE p.content_id = c.id
                    AND p.user_id = current_user_id()
                    AND p.status = 'completed'
                )
            )
        )
    );

-- -----------------------------------------------------------------------------
-- 5.9 PURCHASES - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY purchases_isolation ON purchases
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            user_id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.10 PAYMENTS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY payments_isolation ON payments
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            user_id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.11 MPESA_TRANSACTIONS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY mpesa_isolation ON mpesa_transactions
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.12 DOWNLOADS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY downloads_isolation ON downloads
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            user_id = current_user_id() OR
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- -----------------------------------------------------------------------------
-- 5.13 AUDIT_LOGS - RLS Policies
-- -----------------------------------------------------------------------------
CREATE POLICY audit_logs_isolation ON audit_logs
    FOR ALL
    USING (
        tenant_id = current_tenant_id() AND (
            current_setting('app.is_admin', TRUE)::boolean = TRUE OR
            current_setting('app.is_superadmin', TRUE)::boolean = TRUE
        )
    );

-- Users can view their own audit logs
CREATE POLICY audit_logs_user_read ON audit_logs
    FOR SELECT
    USING (
        tenant_id = current_tenant_id() AND 
        user_id = current_user_id()
    );

-- ============================================================================
-- 6. AUDIT LOGGING TRIGGER
-- ============================================================================

CREATE OR REPLACE FUNCTION audit_trigger_function()
RETURNS TRIGGER AS $$
DECLARE
    old_data JSONB;
    new_data JSONB;
    changes JSONB;
    audit_action audit_action_type;
    description TEXT;
BEGIN
    -- Determine action type
    IF TG_OP = 'INSERT' THEN
        audit_action := 'CREATE';
        old_data := NULL;
        new_data := to_jsonb(NEW);
        changes := new_data;
        description := format('Created %s with ID %s', TG_TABLE_NAME, NEW.id);
    ELSIF TG_OP = 'UPDATE' THEN
        audit_action := 'UPDATE';
        old_data := to_jsonb(OLD);
        new_data := to_jsonb(NEW);
        -- Calculate changes
        changes := jsonb_object_agg(key, value) 
            FROM jsonb_each(new_data) 
            WHERE new_data->key IS DISTINCT FROM old_data->key;
        description := format('Updated %s with ID %s', TG_TABLE_NAME, NEW.id);
    ELSIF TG_OP = 'DELETE' THEN
        audit_action := 'DELETE';
        old_data := to_jsonb(OLD);
        new_data := NULL;
        changes := old_data;
        description := format('Deleted %s with ID %s', TG_TABLE_NAME, OLD.id);
    END IF;

    -- Insert audit log
    INSERT INTO audit_logs (
        tenant_id,
        user_id,
        action,
        resource_type,
        resource_id,
        old_data,
        new_data,
        changes,
        description,
        ip_address,
        user_agent,
        request_id,
        severity
    ) VALUES (
        COALESCE(NEW.tenant_id, OLD.tenant_id),
        current_user_id(),
        audit_action,
        TG_TABLE_NAME,
        COALESCE(NEW.id, OLD.id),
        old_data,
        new_data,
        changes,
        description,
        NULLIF(current_setting('app.client_ip', TRUE), '')::INET,
        NULLIF(current_setting('app.user_agent', TRUE), ''),
        NULLIF(current_setting('app.request_id', TRUE), ''),
        CASE 
            WHEN TG_OP = 'DELETE' THEN 'warning'
            ELSE 'info'
        END
    );

    -- Return appropriate value
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create audit triggers for key tables
CREATE TRIGGER trg_audit_tenants
    AFTER INSERT OR UPDATE OR DELETE ON tenants
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trg_audit_users
    AFTER INSERT OR UPDATE OR DELETE ON users
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trg_audit_content
    AFTER INSERT OR UPDATE OR DELETE ON content
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trg_audit_content_files
    AFTER INSERT OR UPDATE OR DELETE ON content_files
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trg_audit_purchases
    AFTER INSERT OR UPDATE OR DELETE ON purchases
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trg_audit_payments
    AFTER INSERT OR UPDATE OR DELETE ON payments
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

-- ============================================================================
-- 7. VIEWS
-- ============================================================================

-- View for tenant analytics
CREATE VIEW tenant_analytics AS
SELECT 
    t.id AS tenant_id,
    t.name AS tenant_name,
    t.status AS tenant_status,
    COUNT(DISTINCT u.id) AS total_users,
    COUNT(DISTINCT c.id) AS total_content,
    COUNT(DISTINCT CASE WHEN c.status = 'published' THEN c.id END) AS published_content,
    COUNT(DISTINCT p.id) AS total_purchases,
    COUNT(DISTINCT CASE WHEN p.status = 'completed' THEN p.id END) AS completed_purchases,
    COALESCE(SUM(CASE WHEN p.status = 'completed' THEN p.total_amount END), 0) AS total_revenue,
    t.created_at,
    t.last_active_at
FROM tenants t
LEFT JOIN users u ON u.tenant_id = t.id AND u.deleted_at IS NULL
LEFT JOIN content c ON c.tenant_id = t.id AND c.deleted_at IS NULL
LEFT JOIN purchases p ON p.tenant_id = t.id
WHERE t.deleted_at IS NULL
GROUP BY t.id, t.name, t.status, t.created_at, t.last_active_at;

COMMENT ON VIEW tenant_analytics IS 'Aggregated analytics view per tenant';

-- View for content with engagement metrics
CREATE VIEW content_engagement AS
SELECT 
    c.id AS content_id,
    c.tenant_id,
    c.title,
    c.content_type,
    c.status,
    c.is_free,
    c.price,
    c.view_count,
    c.like_count,
    c.share_count,
    c.comment_count,
    c.download_count,
    c.purchase_count,
    c.rating_average,
    c.rating_count,
    COUNT(DISTINCT d.id) AS total_downloads,
    COUNT(DISTINCT CASE WHEN d.status = 'completed' THEN d.id END) AS successful_downloads,
    COALESCE(SUM(CASE WHEN p.status = 'completed' THEN p.total_amount END), 0) AS total_revenue,
    c.published_at,
    c.created_at
FROM content c
LEFT JOIN downloads d ON d.content_id = c.id
LEFT JOIN purchases p ON p.content_id = c.id
WHERE c.deleted_at IS NULL
GROUP BY c.id, c.tenant_id, c.title, c.content_type, c.status, c.is_free, c.price,
         c.view_count, c.like_count, c.share_count, c.comment_count, c.download_count,
         c.purchase_count, c.rating_average, c.rating_count, c.published_at, c.created_at;

COMMENT ON VIEW content_engagement IS 'Content performance and engagement metrics';

-- View for user activity summary
CREATE VIEW user_activity_summary AS
SELECT 
    u.id AS user_id,
    u.tenant_id,
    u.email,
    u.display_name,
    u.is_active,
    u.is_premium,
    u.created_at,
    u.last_login_at,
    COUNT(DISTINCT s.id) AS active_sessions,
    COUNT(DISTINCT p.id) AS total_purchases,
    COUNT(DISTINCT CASE WHEN p.status = 'completed' THEN p.id END) AS completed_purchases,
    COALESCE(SUM(CASE WHEN p.status = 'completed' THEN p.total_amount END), 0) AS total_spent,
    COUNT(DISTINCT d.id) AS total_downloads,
    COUNT(DISTINCT CASE WHEN d.status = 'completed' THEN d.id END) AS successful_downloads
FROM users u
LEFT JOIN user_sessions s ON s.user_id = u.id AND s.is_active = TRUE AND s.expires_at > NOW()
LEFT JOIN purchases p ON p.user_id = u.id
LEFT JOIN downloads d ON d.user_id = u.id
WHERE u.deleted_at IS NULL
GROUP BY u.id, u.tenant_id, u.email, u.display_name, u.is_active, u.is_premium, u.created_at, u.last_login_at;

COMMENT ON VIEW user_activity_summary IS 'User activity and engagement summary';

-- ============================================================================
-- 8. INITIAL DATA
-- ============================================================================

-- Create a default system tenant (for platform administration)
INSERT INTO tenants (
    id,
    subdomain,
    name,
    slug,
    description,
    status,
    contact_email,
    plan_type,
    setup_completed_at
) VALUES (
    '00000000-0000-0000-0000-000000000001',
    'system',
    'System Administration',
    'system',
    'Platform system administration tenant',
    'active',
    'admin@platform.com',
    'enterprise',
    NOW()
) ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 9. COMMENTS SUMMARY
-- ============================================================================

-- Add schema-level comment
COMMENT ON SCHEMA public IS 'Multi-tenant creator platform database schema with row-level security, soft deletes, and partitioning';

-- ============================================================================
-- END OF SCHEMA
-- ============================================================================
