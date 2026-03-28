#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# prune-all.sh — Remove unused Docker resources safely
# Usage: ./docker/prune-all.sh [--all] [--dry-run]
#
# Flags:
#   --all      Also remove unused images (not just dangling)
#   --dry-run  Show what would be removed without deleting
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${GREEN}[prune]${NC}   $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}    $*"; }
info() { echo -e "${CYAN}[info]${NC}    $*"; }

REMOVE_ALL=false
DRY_RUN=false

for arg in "$@"; do
  case $arg in
    --all)     REMOVE_ALL=true ;;
    --dry-run) DRY_RUN=true ;;
  esac
done

command -v docker &>/dev/null       || { echo "Docker not found"; exit 1; }
docker info &>/dev/null 2>&1        || { echo "Docker daemon not running"; exit 1; }

$DRY_RUN && warn "DRY RUN — nothing will be deleted"

# ── Helper: disk usage before ─────────────────────────
du_before() { docker system df --format '{{.Size}}' 2>/dev/null | head -1 || echo "n/a"; }

echo ""
echo -e "${CYAN}Docker resource usage BEFORE:${NC}"
docker system df
echo ""

# ── Stopped containers ────────────────────────────────
STOPPED=$(docker ps -aq --filter status=exited --filter status=created 2>/dev/null | wc -l)
if [[ $STOPPED -gt 0 ]]; then
  log "Found $STOPPED stopped container(s)..."
  if ! $DRY_RUN; then
    docker container prune -f
    log "Stopped containers removed ✓"
  else
    docker ps -aq --filter status=exited --filter status=created | while read -r id; do
      docker inspect --format "  would remove: {{.Name}} ({{.Id | printf \"%.12s\"}})" "$id"
    done
  fi
else
  info "No stopped containers"
fi

# ── Dangling images ───────────────────────────────────
DANGLING=$(docker images -qf dangling=true 2>/dev/null | wc -l)
if [[ $DANGLING -gt 0 ]]; then
  log "Found $DANGLING dangling image(s)..."
  if ! $DRY_RUN; then
    docker image prune -f
    log "Dangling images removed ✓"
  fi
else
  info "No dangling images"
fi

# ── Unused images (--all flag) ────────────────────────
if $REMOVE_ALL; then
  warn "--all flag: removing ALL unused images (not running in any container)"
  if ! $DRY_RUN; then
    docker image prune -af
    log "All unused images removed ✓"
  else
    info "Would run: docker image prune -af"
  fi
fi

# ── Unused volumes ────────────────────────────────────
VOLS=$(docker volume ls -qf dangling=true 2>/dev/null | wc -l)
if [[ $VOLS -gt 0 ]]; then
  log "Found $VOLS unused volume(s)..."
  if ! $DRY_RUN; then
    docker volume prune -f
    log "Unused volumes removed ✓"
  fi
else
  info "No unused volumes"
fi

# ── Unused networks ───────────────────────────────────
if ! $DRY_RUN; then
  docker network prune -f &>/dev/null
  log "Unused networks removed ✓"
fi

# ── Build cache ───────────────────────────────────────
if ! $DRY_RUN; then
  docker builder prune -f &>/dev/null
  log "Build cache cleared ✓"
fi

echo ""
echo -e "${CYAN}Docker resource usage AFTER:${NC}"
$DRY_RUN || docker system df
echo ""
log "Done ✓"
