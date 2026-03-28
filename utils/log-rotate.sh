#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# log-rotate.sh — Compress and archive old log files
# Usage: ./utils/log-rotate.sh <log-dir> [--days <n>] [--dry-run] [--delete]
#
# Flags:
#   --days <n>   Compress logs older than N days (default: 7)
#   --dry-run    Show what would be rotated without doing it
#   --delete     Delete archives older than 30 days
#
# Examples:
#   ./utils/log-rotate.sh /var/log/myapp
#   ./utils/log-rotate.sh /var/log/myapp --days 3 --delete
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${GREEN}[log-rotate]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}       $*"; }

[[ $# -lt 1 ]] && { echo "Usage: $0 <log-dir> [--days <n>] [--dry-run] [--delete]"; exit 1; }

LOG_DIR="$1"; shift
DAYS=7
DRY_RUN=false
DELETE_OLD=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --days)   shift; DAYS="$1" ;;
    --dry-run) DRY_RUN=true ;;
    --delete)  DELETE_OLD=true ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
  shift
done

[[ -d "$LOG_DIR" ]] || { echo "Directory not found: $LOG_DIR"; exit 1; }

$DRY_RUN && warn "DRY RUN — no files will be modified"

COMPRESSED=0
SKIPPED=0
SAVED_BYTES=0

log "Scanning: ${LOG_DIR} (files older than ${DAYS} days)"
echo ""

# ── Compress old .log files ───────────────────────────
while IFS= read -r -d '' logfile; do
  [[ "$logfile" == *.gz ]] && continue

  ORIG_SIZE=$(stat -c%s "$logfile" 2>/dev/null || echo 0)
  ARCHIVE="${logfile}.gz"

  if $DRY_RUN; then
    echo -e "  ${CYAN}[dry-run]${NC} would compress: $logfile ($(numfmt --to=iec-i --suffix=B $ORIG_SIZE 2>/dev/null || echo "${ORIG_SIZE}B"))"
    ((COMPRESSED++))
    continue
  fi

  gzip -9 -f "$logfile"

  if [[ -f "$ARCHIVE" ]]; then
    NEW_SIZE=$(stat -c%s "$ARCHIVE" 2>/dev/null || echo 0)
    SAVED=$((ORIG_SIZE - NEW_SIZE))
    SAVED_BYTES=$((SAVED_BYTES + SAVED))
    echo -e "  ${GREEN}compressed${NC}: $(basename "$logfile")  $(numfmt --to=iec-i --suffix=B $ORIG_SIZE 2>/dev/null || echo "${ORIG_SIZE}B") → $(numfmt --to=iec-i --suffix=B $NEW_SIZE 2>/dev/null || echo "${NEW_SIZE}B")"
    ((COMPRESSED++))
  fi
done < <(find "$LOG_DIR" -type f -name "*.log" -mtime +"$DAYS" -print0 2>/dev/null)

# ── Delete old archives (30 days) ─────────────────────
if $DELETE_OLD; then
  log "Removing .gz archives older than 30 days..."
  while IFS= read -r -d '' archive; do
    if $DRY_RUN; then
      echo -e "  ${CYAN}[dry-run]${NC} would delete: $archive"
    else
      rm -f "$archive"
      echo -e "  deleted: $archive"
    fi
  done < <(find "$LOG_DIR" -type f -name "*.log.gz" -mtime +30 -print0 2>/dev/null)
fi

# ── Summary ───────────────────────────────────────────
echo ""
log "Done ✓"
echo "  Files compressed: ${COMPRESSED}"
if ! $DRY_RUN && [[ $SAVED_BYTES -gt 0 ]]; then
  echo "  Space saved:      $(numfmt --to=iec-i --suffix=B $SAVED_BYTES 2>/dev/null || echo "${SAVED_BYTES}B")"
fi
echo ""
