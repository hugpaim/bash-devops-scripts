#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# cleanup-branches.sh — Delete merged Git branches
# Usage: ./git/cleanup-branches.sh [--remote] [--dry-run]
#
# Flags:
#   --remote   Also delete merged branches on origin
#   --dry-run  Show what would be deleted without deleting
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${GREEN}[cleanup]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}    $*"; }
info() { echo -e "${CYAN}[info]${NC}    $*"; }

CLEAN_REMOTE=false
DRY_RUN=false

for arg in "$@"; do
  case "$arg" in
    --remote)  CLEAN_REMOTE=true ;;
    --dry-run) DRY_RUN=true ;;
  esac
done

command -v git &>/dev/null || { echo "Git not found"; exit 1; }
git rev-parse --git-dir &>/dev/null || { echo "Not inside a Git repository"; exit 1; }

CURRENT=$(git branch --show-current)
DEFAULT="main"
# Detect default branch (main or master)
git show-ref --verify --quiet refs/heads/main   && DEFAULT="main"
git show-ref --verify --quiet refs/heads/master && DEFAULT="master"

$DRY_RUN && warn "DRY RUN — no branches will be deleted"

# ── Sync with remote ──────────────────────────────────
log "Fetching and pruning remote references..."
git fetch --prune --quiet

# ── Switch to default branch ──────────────────────────
if [[ "$CURRENT" != "$DEFAULT" ]]; then
  log "Switching to $DEFAULT..."
  git checkout "$DEFAULT" --quiet
fi
git pull --quiet origin "$DEFAULT" 2>/dev/null || true

# ── Local branches ────────────────────────────────────
MERGED_LOCAL=$(git branch --merged "$DEFAULT" \
  | grep -v "^\*" \
  | grep -v "^\s*${DEFAULT}$" \
  | grep -v "^\s*master$" \
  | sed 's/^[[:space:]]*//')

LOCAL_COUNT=$(echo "$MERGED_LOCAL" | grep -c '\S' || true)

if [[ $LOCAL_COUNT -eq 0 ]]; then
  info "No merged local branches to clean"
else
  log "Found ${LOCAL_COUNT} merged local branch(es):"
  echo "$MERGED_LOCAL" | while read -r branch; do
    [[ -z "$branch" ]] && continue
    if $DRY_RUN; then
      echo "  [dry-run] would delete: $branch"
    else
      git branch -d "$branch"
      echo -e "  ${GREEN}deleted${NC}: $branch"
    fi
  done
fi

# ── Remote branches ───────────────────────────────────
if $CLEAN_REMOTE; then
  log "Checking merged remote branches on origin..."
  MERGED_REMOTE=$(git branch -r --merged "origin/$DEFAULT" \
    | grep "origin/" \
    | grep -v "origin/${DEFAULT}$" \
    | grep -v "origin/master$" \
    | grep -v "origin/HEAD" \
    | sed 's|origin/||' \
    | sed 's/^[[:space:]]*//')

  REMOTE_COUNT=$(echo "$MERGED_REMOTE" | grep -c '\S' || true)

  if [[ $REMOTE_COUNT -eq 0 ]]; then
    info "No merged remote branches to clean"
  else
    log "Found ${REMOTE_COUNT} merged remote branch(es):"
    echo "$MERGED_REMOTE" | while read -r branch; do
      [[ -z "$branch" ]] && continue
      if $DRY_RUN; then
        echo "  [dry-run] would delete remote: origin/$branch"
      else
        git push origin --delete "$branch" --quiet
        echo -e "  ${GREEN}deleted remote${NC}: origin/$branch"
      fi
    done
  fi
fi

echo ""
log "Branch cleanup complete ✓"
echo ""
echo "  Current branch: $(git branch --show-current)"
echo "  Local branches: $(git branch | wc -l | tr -d ' ')"
echo ""
