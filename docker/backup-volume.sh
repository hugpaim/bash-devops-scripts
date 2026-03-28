#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# backup-volume.sh — Backup a Docker volume to tar.gz
# Usage: ./docker/backup-volume.sh <volume-name> [output-dir]
#
# Examples:
#   ./docker/backup-volume.sh postgres_data
#   ./docker/backup-volume.sh grafana_data /backups
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log()  { echo -e "${GREEN}[backup]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}   $*"; }
err()  { echo -e "${RED}[error]${NC}  $*" >&2; exit 1; }

# ── Args ──────────────────────────────────────────────
[[ $# -lt 1 ]] && err "Usage: $0 <volume-name> [output-dir]"

VOLUME_NAME="$1"
OUTPUT_DIR="${2:-$HOME/docker-backups}"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
ARCHIVE_NAME="${VOLUME_NAME}_${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="${OUTPUT_DIR}/${ARCHIVE_NAME}"

# ── Checks ────────────────────────────────────────────
command -v docker &>/dev/null    || err "Docker not found"
docker info &>/dev/null 2>&1     || err "Docker daemon not running"

docker volume inspect "$VOLUME_NAME" &>/dev/null || \
  err "Volume '$VOLUME_NAME' does not exist. List volumes: docker volume ls"

# ── Create output dir ─────────────────────────────────
mkdir -p "$OUTPUT_DIR"

# ── Backup ────────────────────────────────────────────
log "Starting backup of volume: ${VOLUME_NAME}"
log "Destination: ${ARCHIVE_PATH}"

docker run --rm \
  -v "${VOLUME_NAME}:/source:ro" \
  -v "${OUTPUT_DIR}:/backup" \
  alpine:3.19 \
  tar czf "/backup/${ARCHIVE_NAME}" -C /source .

# ── Verify ────────────────────────────────────────────
if [[ -f "$ARCHIVE_PATH" ]]; then
  SIZE=$(du -sh "$ARCHIVE_PATH" | cut -f1)
  FILES=$(docker run --rm \
    -v "${OUTPUT_DIR}:/backup:ro" \
    alpine:3.19 \
    sh -c "tar tzf /backup/${ARCHIVE_NAME} | wc -l" 2>/dev/null || echo "?")

  log "Backup complete ✓"
  echo ""
  echo "  Volume:   ${VOLUME_NAME}"
  echo "  Archive:  ${ARCHIVE_PATH}"
  echo "  Size:     ${SIZE}"
  echo "  Files:    ${FILES}"
  echo ""
  log "Restore command:"
  echo "  docker run --rm -v ${VOLUME_NAME}:/target -v ${OUTPUT_DIR}:/backup alpine:3.19 \\"
  echo "    tar xzf /backup/${ARCHIVE_NAME} -C /target"
  echo ""
else
  err "Backup file not found — something went wrong"
fi

# ── Cleanup old backups (keep last 7) ─────────────────
OLD_COUNT=$(ls -1 "${OUTPUT_DIR}/${VOLUME_NAME}_"*.tar.gz 2>/dev/null | wc -l)
if [[ $OLD_COUNT -gt 7 ]]; then
  warn "Keeping only 7 most recent backups, removing $((OLD_COUNT - 7)) old archive(s)..."
  ls -1t "${OUTPUT_DIR}/${VOLUME_NAME}_"*.tar.gz | tail -n +8 | xargs rm -f
fi
