#!/bin/bash
set -e

# =============================================================================
# Trajectory Platform — Aftermarket Nerve Center Launch Script
# =============================================================================
# Serves the dashboard on port 5008:
#   - Port 5008: Aftermarket Nerve Center (3 personas: CEO, VP Aftermarket, Sales)
#
# Usage:
#   bash launch-trajectory.sh
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT=5008

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
NC='\033[0m'

echo ""
echo -e "${PURPLE}╔══════════════════════════════════════════════════════╗${NC}"
echo -e "${PURPLE}║  ${NC}Trajectory Platform                                ${PURPLE}║${NC}"
echo -e "${PURPLE}║  ${NC}Aftermarket Nerve Center                           ${PURPLE}║${NC}"
echo -e "${PURPLE}║  ${NC}Powered by EcliptOS Vera                           ${PURPLE}║${NC}"
echo -e "${PURPLE}╚══════════════════════════════════════════════════════╝${NC}"
echo ""

# ─── Check files ───
if [ ! -f "$SCRIPT_DIR/studio/index.html" ]; then
  echo -e "${RED}[ERROR]${NC} studio/index.html not found"
  exit 1
fi
echo -e "${GREEN}[OK]${NC}    Dashboard file found"

# ─── Check Node.js ───
if ! command -v npx &> /dev/null; then
  echo -e "${RED}[ERROR]${NC} npx not found. Install Node.js v16+ from https://nodejs.org/"
  exit 1
fi
echo -e "${GREEN}[OK]${NC}    Node.js / npx available"

echo ""
echo -e "  ${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  ${GREEN}  Aftermarket Nerve Center:    http://localhost:$PORT${NC}"
echo -e "  ${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  ${CYAN}Port $PORT — Aftermarket Nerve Center${NC}"
echo -e "    1. Strategic Level — CEO (Joakim)"
echo -e "    2. Functional Level — VP Aftermarket (Helen)"
echo -e "    3. Execution Level — Sales Rep (Jeri)"
echo ""
echo -e "  Press ${YELLOW}Ctrl+C${NC} to stop the server."
echo ""

npx http-server "$SCRIPT_DIR/studio" -p $PORT -c-1 --cors -s
