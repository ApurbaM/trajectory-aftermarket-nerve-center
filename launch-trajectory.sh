#!/bin/bash
set -e

# =============================================================================
# Trajectory Platform — Launch Script
# =============================================================================
# Serves two dashboards:
#   - Port 5009: Command View (connected to EcliptOS Vera backend)
#   - Port 5008: Studio View (3 personas with cascading flow)
#
# Usage:
#   bash launch-trajectory.sh                # Launch both dashboards
#   bash launch-trajectory.sh --with-vera    # Also run Vera Hub setup
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT_COMMAND=5009
PORT_STUDIO=5008
WITH_VERA=false

while [[ $# -gt 0 ]]; do
  case $1 in
    --with-vera) WITH_VERA=true; shift ;;
    *) shift ;;
  esac
done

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
if [ ! -f "$SCRIPT_DIR/standalone/index.html" ]; then
  echo -e "${RED}[ERROR]${NC} standalone/index.html not found"
  exit 1
fi
if [ ! -f "$SCRIPT_DIR/studio/index.html" ]; then
  echo -e "${RED}[ERROR]${NC} studio/index.html not found"
  exit 1
fi
echo -e "${GREEN}[OK]${NC}    Dashboard files found"

# ─── Check Node.js ───
if ! command -v npx &> /dev/null; then
  echo -e "${RED}[ERROR]${NC} npx not found. Install Node.js v16+ from https://nodejs.org/"
  exit 1
fi
echo -e "${GREEN}[OK]${NC}    Node.js / npx available"

# ─── Vera Hub backend integration (optional) ───
if [ "$WITH_VERA" = true ]; then
  echo ""
  echo -e "${BLUE}[INFO]${NC}  Running Vera Hub backend integration..."
  if [ -f "$SCRIPT_DIR/dist/setup-trajectory.sh" ]; then
    bash "$SCRIPT_DIR/dist/setup-trajectory.sh"
    echo ""
  else
    echo -e "${YELLOW}[WARN]${NC}  dist/setup-trajectory.sh not found — skipping"
  fi
fi

# ─── Launch both dashboards ───
echo ""
echo -e "  ${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  ${GREEN}  Command View (EcliptOS Vera):    http://localhost:$PORT_COMMAND${NC}"
echo -e "  ${GREEN}  Studio View (Standalone):         http://localhost:$PORT_STUDIO${NC}"
echo -e "  ${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  ${CYAN}Port $PORT_COMMAND — Command View${NC} (connected to EcliptOS Vera backend)"
echo -e "    Live data from Vera Hub, AI chat via Strategy/Growth/Sales Agents"
echo ""
echo -e "  ${CYAN}Port $PORT_STUDIO — Studio View${NC} (standalone demo)"
echo -e "    1. Strategic Level — CEO (Joakim)"
echo -e "    2. Functional Level — VP Aftermarket (Helen)"
echo -e "    3. Execution Level — Sales Rep (Jeri)"
echo ""
echo -e "  Press ${YELLOW}Ctrl+C${NC} to stop both servers."
echo ""

npx http-server "$SCRIPT_DIR/studio" -p $PORT_STUDIO -c-1 --cors -s &
STUDIO_PID=$!
trap "kill $STUDIO_PID 2>/dev/null; exit" INT TERM

npx http-server "$SCRIPT_DIR/standalone" -p $PORT_COMMAND -c-1 --cors -s
