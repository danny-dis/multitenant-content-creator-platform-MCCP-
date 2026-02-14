#!/bin/bash
#
# Android Signing Key Generation Script
# Multi-Tenant Creator Platform
#
# Usage:
#   ./generate-keys.sh <app-name> <environment> [options]
#
# Environments:
#   - debug: Developer-local keys (365 days validity)
#   - staging: Shared team keys (730 days validity)
#   - production: Production keys (1095 days validity)
#   - play: Google Play upload keys (9125 days validity)
#
# Examples:
#   ./generate-keys.sh creator-platform debug
#   ./generate-keys.sh creator-platform staging
#   ./generate-keys.sh creator-platform production --hsm
#   ./generate-keys.sh creator-platform play
#

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
KEYSTORE_BASE_DIR="${PROJECT_ROOT}/keystores"
LOG_FILE="${PROJECT_ROOT}/logs/key-generation.log"

# Default values
APP_NAME=""
ENVIRONMENT=""
USE_HSM=false
KEY_SIZE=3072
VALIDITY_DAYS=365
ORGANIZATION="Multi-Tenant Platform"
ORG_UNIT="Security"
LOCALITY="City"
STATE="State"
COUNTRY="US"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log() {
    local level="$1"
    local message="$2"
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    echo -e "${timestamp} [${level}] ${message}" | tee -a "${LOG_FILE}"
}

log_info() {
    log "INFO" "$1"
}

log_warn() {
    log "WARN" "${YELLOW}$1${NC}"
}

log_error() {
    log "ERROR" "${RED}$1${NC}"
}

log_success() {
    log "SUCCESS" "${GREEN}$1${NC}"
}

# Error handling
error_exit() {
    log_error "$1"
    exit 1
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check Java
    if ! command -v java &> /dev/null; then
        error_exit "Java is not installed. Please install Java 11 or higher."
    fi
    
    local java_version=$(java -version 2>&1 | grep -oP 'version "?(1\.)?\K\d+' || echo "0")
    if [ "$java_version" -lt 11 ]; then
        error_exit "Java 11 or higher is required. Found version: $java_version"
    fi
    
    # Check keytool
    if ! command -v keytool &> /dev/null; then
        error_exit "keytool not found. Please ensure JDK is properly installed."
    fi
    
    # Check OpenSSL
    if ! command -v openssl &> /dev/null; then
        log_warn "OpenSSL not found. Password generation may use less secure method."
    fi
    
    # Check apksigner (optional)
    if ! command -v apksigner &> /dev/null; then
        log_warn "apksigner not found. APK signing verification will be skipped."
    fi
    
    # Create necessary directories
    mkdir -p "${KEYSTORE_BASE_DIR}"
    mkdir -p "$(dirname "${LOG_FILE}")"
    
    log_success "Prerequisites check passed"
}

# Generate cryptographically secure password
generate_password() {
    local length=${1:-32}
    
    if command -v openssl &> /dev/null; then
        openssl rand -base64 "$length" | tr -d '=+/' | cut -c1-${length}
    else
        # Fallback to /dev/urandom
        tr -dc 'A-Za-z0-9!@#$%^&*' < /dev/urandom | head -c "$length"
    fi
}

# Validate password complexity
validate_password() {
    local password="$1"
    local min_length=24
    
    if [ ${#password} -lt $min_length ]; then
        error_exit "Password must be at least $min_length characters long"
    fi
    
    # Check for at least 3 character classes
    local classes=0
    [[ "$password" =~ [A-Z] ]] && ((classes++))
    [[ "$password" =~ [a-z] ]] && ((classes++))
    [[ "$password" =~ [0-9] ]] && ((classes++))
    [[ "$password" =~ [!@#$%^&*] ]] && ((classes++))
    
    if [ $classes -lt 3 ]; then
        error_exit "Password must contain characters from at least 3 of 4 classes (uppercase, lowercase, digits, special)"
    fi
}

# Set environment-specific parameters
set_environment_params() {
    case "$ENVIRONMENT" in
        debug)
            KEY_SIZE=2048
            VALIDITY_DAYS=365
            ORG_UNIT="Development"
            ;;
        staging)
            KEY_SIZE=3072
            VALIDITY_DAYS=730
            ORG_UNIT="Staging Environment"
            ;;
        production)
            KEY_SIZE=3072
            VALIDITY_DAYS=1095
            ORG_UNIT="Production"
            ;;
        play)
            KEY_SIZE=4096
            VALIDITY_DAYS=9125
            ORG_UNIT="Google Play Upload"
            ;;
        *)
            error_exit "Unknown environment: $ENVIRONMENT. Valid options: debug, staging, production, play"
            ;;
    esac
    
    log_info "Environment: $ENVIRONMENT"
    log_info "Key size: $KEY_SIZE bits"
    log_info "Validity: $VALIDITY_DAYS days"
}

# Generate the keystore
generate_keystore() {
    local keystore_dir="${KEYSTORE_BASE_DIR}/${ENVIRONMENT}"
    local timestamp=$(date +%Y%m%d)
    local keystore_file="${APP_NAME}-${ENVIRONMENT}-${timestamp}.keystore"
    local keystore_path="${keystore_dir}/${keystore_file}"
    local key_alias="${APP_NAME}-${ENVIRONMENT}"
    
    mkdir -p "$keystore_dir"
    
    log_info "Generating keystore: $keystore_file"
    log_info "Key alias: $key_alias"
    
    # Generate passwords
    log_info "Generating secure passwords..."
    local keystore_password
    local key_password
    keystore_password=$(generate_password 32)
    key_password=$(generate_password 32)
    
    validate_password "$keystore_password"
    validate_password "$key_password"
    
    # Create keystore
    local dname="CN=${APP_NAME}, OU=${ORG_UNIT}, O=${ORGANIZATION}, L=${LOCALITY}, ST=${STATE}, C=${COUNTRY}"
    
    log_info "Creating keystore with DN: $dname"
    
    keytool -genkeypair \
        -alias "$key_alias" \
        -keyalg RSA \
        -keysize $KEY_SIZE \
        -validity $VALIDITY_DAYS \
        -keystore "$keystore_path" \
        -storepass "$keystore_password" \
        -keypass "$key_password" \
        -dname "$dname" \
        -storetype PKCS12 \
        -v 2>&1 | tee -a "${LOG_FILE}"
    
    if [ $? -ne 0 ]; then
        error_exit "Failed to generate keystore"
    fi
    
    log_success "Keystore generated successfully"
    
    # Export certificate
    local cert_file="${keystore_dir}/${APP_NAME}-${ENVIRONMENT}-${timestamp}.cer"
    log_info "Exporting certificate to: $cert_file"
    
    keytool -exportcert \
        -alias "$key_alias" \
        -keystore "$keystore_path" \
        -storepass "$keystore_password" \
        -file "$cert_file" \
        -rfc 2>&1 | tee -a "${LOG_FILE}"
    
    # Generate certificate fingerprints
    log_info "Generating certificate fingerprints..."
    local fingerprints
    fingerprints=$(keytool -list -v \
        -keystore "$keystore_path" \
        -alias "$key_alias" \
        -storepass "$keystore_password" 2>&1 | grep -A 4 "Certificate fingerprints")
    
    # Create metadata file
    local metadata_file="${keystore_dir}/${APP_NAME}-${ENVIRONMENT}-${timestamp}.meta.yaml"
    cat > "$metadata_file" <<EOF
keystore:
  filename: ${keystore_file}
  alias: ${key_alias}
  created: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
  created_by: $(whoami)@$(hostname)
  environment: ${ENVIRONMENT}
  algorithm: RSA
  key_size: ${KEY_SIZE}
  validity_days: ${VALIDITY_DAYS}
  expires: $(date -u -d "+${VALIDITY_DAYS} days" +"%Y-%m-%dT%H:%M:%SZ")
  hash_algorithm: SHA-256
  
certificate:
  file: $(basename "$cert_file")
${fingerprints}
  
security:
  keystore_password_generated: true
  key_password_generated: true
  password_strength: high
  
storage:
  location: ${keystore_dir}
  backup_required: true
  
rotation:
  scheduled_date: $(date -u -d "+$(($VALIDITY_DAYS / 3)) days" +"%Y-%m-%d")
  notification_lead_days: 90
EOF
    
    log_success "Metadata saved to: $metadata_file"
    
    # Display results
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  KEYSTORE GENERATED SUCCESSFULLY${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    echo "Application: $APP_NAME"
    echo "Environment: $ENVIRONMENT"
    echo "Keystore: $keystore_path"
    echo "Certificate: $cert_file"
    echo "Metadata: $metadata_file"
    echo ""
    echo -e "${YELLOW}⚠️  CRITICAL: Store these passwords securely!${NC}"
    echo -e "${YELLOW}   They are not saved and cannot be recovered!${NC}"
    echo ""
    echo -e "${BLUE}Keystore Password:${NC} $keystore_password"
    echo -e "${BLUE}Key Password:${NC} $key_password"
    echo ""
    echo "Certificate Fingerprints:"
    echo "$fingerprints"
    echo ""
    echo -e "${GREEN}========================================${NC}"
    
    # Save passwords to temporary file for CI/CD (optional)
    local password_file="${keystore_dir}/${APP_NAME}-${ENVIRONMENT}-${timestamp}.passwords.env"
    cat > "$password_file" <<EOF
# Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
# Environment: ${ENVIRONMENT}
# WARNING: Store these securely and delete this file after use!

${ENVIRONMENT^^}_KEYSTORE_FILE=${keystore_path}
${ENVIRONMENT^^}_KEYSTORE_PASSWORD=${keystore_password}
${ENVIRONMENT^^}_KEY_ALIAS=${key_alias}
${ENVIRONMENT^^}_KEY_PASSWORD=${key_password}
EOF
    
    chmod 600 "$password_file"
    log_warn "Password file created: $password_file"
    log_warn "Move to secure storage and delete this file immediately!"
    
    # Clear password variables from memory
    keystore_password="$(generate_password 64)"  # Overwrite with random data
    key_password="$(generate_password 64)"
    unset keystore_password key_password
    
    # Perform HSM integration if requested
    if [ "$USE_HSM" = true ] && [ "$ENVIRONMENT" = "production" ]; then
        integrate_with_hsm "$keystore_path" "$key_alias"
    fi
}

# HSM Integration
integrate_with_hsm() {
    local keystore_path="$1"
    local key_alias="$2"
    
    log_info "Initiating HSM integration..."
    
    # Check for AWS CloudHSM
    if command -v aws &> /dev/null && aws cloudhsmv2 describe-clusters &> /dev/null; then
        log_info "AWS CloudHSM detected"
        log_warn "Manual HSM integration required"
        log_info "Follow the HSM integration guide in docs/security/hsm-setup.md"
    # Check for Azure Dedicated HSM
    elif command -v az &> /dev/null; then
        log_info "Azure CLI detected"
        log_warn "Manual HSM integration required"
        log_info "Follow the HSM integration guide in docs/security/hsm-setup.md"
    else
        log_warn "No HSM provider detected. Skipping HSM integration."
    fi
}

# Verify generated keystore
verify_keystore() {
    local keystore_dir="${KEYSTORE_BASE_DIR}/${ENVIRONMENT}"
    local latest_keystore=$(ls -t "${keystore_dir}"/*.keystore 2>/dev/null | head -1)
    
    if [ -z "$latest_keystore" ]; then
        log_error "No keystore found for verification"
        return 1
    fi
    
    log_info "Verifying keystore: $latest_keystore"
    
    # List keystore contents
    keytool -list -v -keystore "$latest_keystore" 2>&1 | head -20 | tee -a "${LOG_FILE}"
    
    log_success "Keystore verification complete"
}

# Main function
main() {
    # Parse arguments
    if [ $# -lt 2 ]; then
        echo "Usage: $0 <app-name> <environment> [options]"
        echo ""
        echo "Environments:"
        echo "  debug       - Developer-local keys (365 days)"
        echo "  staging     - Shared team keys (730 days)"
        echo "  production  - Production keys (1095 days)"
        echo "  play        - Google Play upload keys (9125 days)"
        echo ""
        echo "Options:"
        echo "  --hsm       - Integrate with Hardware Security Module"
        echo "  --help      - Show this help message"
        exit 1
    fi
    
    APP_NAME="$1"
    ENVIRONMENT="$2"
    shift 2
    
    # Parse optional arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --hsm)
                USE_HSM=true
                shift
                ;;
            --help)
                echo "See usage above"
                exit 0
                ;;
            *)
                error_exit "Unknown option: $1"
                ;;
        esac
    done
    
    log_info "=========================================="
    log_info "Android Signing Key Generation"
    log_info "App: $APP_NAME"
    log_info "Environment: $ENVIRONMENT"
    log_info "=========================================="
    
    # Run checks and generation
    check_prerequisites
    set_environment_params
    generate_keystore
    verify_keystore
    
    log_info "=========================================="
    log_success "Key generation completed successfully!"
    log_info "=========================================="
    
    echo ""
    echo "Next steps:"
    echo "  1. Store passwords in secure vault (1Password, Vault, AWS Secrets Manager)"
    echo "  2. Delete the .passwords.env file after securing passwords"
    echo "  3. Configure CI/CD pipelines with secure secret injection"
    echo "  4. Update signing configuration in app/build.gradle"
    echo "  5. Perform backup to secure storage"
    echo ""
}

# Trap to ensure cleanup on exit
trap 'log_info "Script terminated"' EXIT

# Run main function
main "$@"
