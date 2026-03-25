#!/bin/bash
set -e

# =============================================================================
# Trajectory Platform — Demo Setup
# =============================================================================
# Loads the Trajectory aftermarket service demo into a running Vera Hub instance.
# Creates schema, imports data, registers datasource, semantic layer, and
# three dashboards (Strategic, Functional, Execution).
#
# Usage:
#   bash setup-trajectory.sh [--project NAME]
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC}    $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}    $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $1"; }

CLI_PROJECT=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --project) CLI_PROJECT="$2"; shift 2 ;;
        --help)
            echo "Usage: bash setup-trajectory.sh [--project NAME]"
            echo "  --project NAME   Must match deploy.sh --project value (default: vera-hub)"
            exit 0 ;;
        *) log_error "Unknown option: $1"; exit 1 ;;
    esac
done

echo ""
echo -e "${PURPLE}=============================================="
echo "  Trajectory Platform — Demo Setup"
echo -e "==============================================${NC}"
echo ""

# Source .env.local
if [ -f "$SCRIPT_DIR/.env.local" ]; then
    set -a; source "$SCRIPT_DIR/.env.local"; set +a
elif [ -f "$PROJECT_DIR/.env.local" ]; then
    log_info "Using .env.local from project root"
    set -a; source "$PROJECT_DIR/.env.local"; set +a
elif [ -f "$SCRIPT_DIR/../../dist/.env.local" ]; then
    log_info "Using .env.local from platform dist"
    set -a; source "$SCRIPT_DIR/../../dist/.env.local"; set +a
else
    log_error ".env.local not found. Copy from your Vera Hub deployment."
    exit 1
fi

PROJECT="${CLI_PROJECT:-${COMPOSE_PROJECT_NAME:-vera-hub}}"
DB_CONTAINER="${PROJECT}-supabase-db-1"

log_info "Project: $PROJECT"
log_info "Database container: $DB_CONTAINER"

if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${DB_CONTAINER}$"; then
    log_error "Container $DB_CONTAINER is not running"
    exit 1
fi
log_success "Container is running"

# Encrypt credentials
log_info "Encrypting datasource credentials..."
KEY_HEX="${ENCRYPTION_KEY:-}"
if [ -z "$KEY_HEX" ] || [ ${#KEY_HEX} -ne 64 ]; then
    KEY_HEX="0000000000000000000000000000000000000000000000000000000000000000"
    log_warn "ENCRYPTION_KEY not found, using dev fallback key"
fi

IV=$(openssl rand -hex 16)
ENCRYPTED=$(echo -n '{"username":"postgres","password":"postgres"}' \
    | openssl enc -aes-256-cbc -K "$KEY_HEX" -iv "$IV" -a 2>/dev/null | tr -d '\n')
ENCRYPTED_HEX=$(echo -n "$ENCRYPTED" | base64 -d 2>/dev/null | xxd -p | tr -d '\n')
CREDS_VALUE="${IV}:${ENCRYPTED_HEX}"
log_success "Credentials encrypted"

# Copy data files
log_info "Copying data files to container..."

copy_to_container() {
    cat "$1" | docker exec -i "$DB_CONTAINER" sh -c "cat > $2"
}

for csv in customer_master service_contracts equipment_installed_base service_revenue_monthly service_revenue_by_type service_revenue_by_region; do
    if [ ! -f "$PROJECT_DIR/data/${csv}.csv" ]; then
        log_error "Missing: $PROJECT_DIR/data/${csv}.csv"
        exit 1
    fi
    copy_to_container "$PROJECT_DIR/data/${csv}.csv" "/tmp/${csv}.csv"
done
log_success "CSV files copied (6 files)"

for jsx in trajectory_strategic trajectory_functional trajectory_execution; do
    if [ ! -f "$SCRIPT_DIR/pages/${jsx}.jsx" ]; then
        log_error "Missing: $SCRIPT_DIR/pages/${jsx}.jsx"
        exit 1
    fi
    copy_to_container "$SCRIPT_DIR/pages/${jsx}.jsx" "/tmp/${jsx}.jsx"
done
log_success "Dashboard files copied (3 files)"

# Run SQL
log_info "Running trajectory.sql..."
echo ""

CREDS_ESCAPED="${CREDS_VALUE//\'/\'\'}"
docker exec -i "$DB_CONTAINER" psql -U postgres -d postgres \
    -v encrypted_creds="'${CREDS_ESCAPED}'" \
    < "$SCRIPT_DIR/trajectory.sql"

# Restart provisioner
PROVISIONER_CONTAINER="${PROJECT}-provisioner-1"
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${PROVISIONER_CONTAINER}$"; then
    log_info "Restarting provisioner..."
    docker restart "$PROVISIONER_CONTAINER" > /dev/null 2>&1
    sleep 5
fi

# Wait for adapter
log_info "Waiting for adapter..."
ADAPTER_CONTAINER=""
for i in $(seq 1 30); do
    ADAPTER_CONTAINER=$(docker ps --format '{{.Names}}' 2>/dev/null | grep "sql-postgres-" | head -1)
    [ -n "$ADAPTER_CONTAINER" ] && break
    sleep 2
done

if [ -n "$ADAPTER_CONTAINER" ]; then
    log_success "Adapter container: $ADAPTER_CONTAINER"
    for i in $(seq 1 30); do
        STATUS=$(docker inspect --format='{{.State.Health.Status}}' "$ADAPTER_CONTAINER" 2>/dev/null || echo "unknown")
        [ "$STATUS" = "healthy" ] && break
        sleep 2
    done
    [ "$STATUS" = "healthy" ] && log_success "Adapter is healthy" || log_warn "Adapter status: $STATUS"
else
    log_warn "Adapter not found -- provisioner will create it"
fi

# Verify namespace
log_info "Verifying graphql_namespace..."
NS=$(docker exec -i "$DB_CONTAINER" psql -U postgres -d postgres -tA -c \
    "SELECT metadata->'adapter'->>'graphql_namespace' FROM public.data_sources WHERE id = '00000000-0000-0000-0000-000000000051';")
if [ "$NS" = "si_trajectory" ]; then
    log_success "graphql_namespace: si_trajectory"
else
    log_warn "Repairing graphql_namespace..."
    docker exec -i "$DB_CONTAINER" psql -U postgres -d postgres -q -c "
    UPDATE public.data_sources
    SET metadata = jsonb_set(
      jsonb_set(
        jsonb_set(metadata, '{adapter,graphql_namespace}', '\"si_trajectory\"'),
        '{adapter,schema_mode}', '\"auto\"'
      ),
      '{adapter,schema_refresh}', '\"on-startup\"'
    )
    WHERE id = '00000000-0000-0000-0000-000000000051';
    "
fi

# Restart gateway
GATEWAY_CONTAINER="${PROJECT}-gateway-1"
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${GATEWAY_CONTAINER}$"; then
    log_info "Restarting gateway (45s)..."
    docker restart "$GATEWAY_CONTAINER" > /dev/null 2>&1
    sleep 45
    log_success "Gateway restarted"
fi

# Cleanup
docker exec "$DB_CONTAINER" sh -c 'rm -f /tmp/customer_master.csv /tmp/service_*.csv /tmp/equipment_*.csv /tmp/trajectory_*.jsx' 2>/dev/null || true

echo ""
echo -e "${PURPLE}=============================================="
log_success "Trajectory Platform setup complete!"
echo -e "==============================================${NC}"
echo ""
echo "  Data source:    si_trajectory"
echo "  Namespace:      si_trajectory (graphql_namespace)"
echo "  Semantic layer: trajectory (8 edges)"
echo "  Dashboards:"
echo "    - Strategic Level — CEO"
echo "    - Functional Level — VP Aftermarket"
echo "    - Execution Level — Sales Rep"
echo ""
echo "  Open Vera Hub at http://localhost:3000 to see dashboards."
echo ""
