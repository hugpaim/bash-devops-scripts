#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# s3-sync.sh — Sync local directory to S3 bucket
# Usage: ./aws/s3-sync.sh <local-dir> <s3://bucket[/prefix]> [flags]
#
# Flags:
#   --dry-run          Preview without uploading
#   --delete           Remove S3 objects not in local dir
#   --profile <name>   AWS profile (default: $AWS_PROFILE or default)
#   --region  <name>   AWS region override
#   --exclude <pattern> Exclude pattern (repeatable)
#
# Examples:
#   ./aws/s3-sync.sh ./dist s3://my-bucket/prod --dry-run
#   ./aws/s3-sync.sh ./backups s3://my-bucket/backups --delete --profile prod
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${GREEN}[s3-sync]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}    $*"; }
err()  { echo -e "${RED}[error]${NC}   $*" >&2; exit 1; }

# ── Args ──────────────────────────────────────────────
[[ $# -lt 2 ]] && err "Usage: $0 <local-dir> <s3://bucket[/prefix]> [flags]"

LOCAL_DIR="$1"; shift
S3_TARGET="$1"; shift

DRY_RUN=false
DELETE=false
PROFILE="${AWS_PROFILE:-default}"
REGION=""
EXCLUDES=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)         DRY_RUN=true ;;
    --delete)          DELETE=true ;;
    --profile) shift;  PROFILE="$1" ;;
    --region)  shift;  REGION="$1" ;;
    --exclude) shift;  EXCLUDES+=("--exclude" "$1") ;;
    *) err "Unknown flag: $1" ;;
  esac
  shift
done

# ── Validate ──────────────────────────────────────────
command -v aws &>/dev/null || err "AWS CLI not found"
[[ -d "$LOCAL_DIR" ]]      || err "Local directory not found: $LOCAL_DIR"
[[ "$S3_TARGET" == s3://* ]] || err "S3 target must start with s3://"

aws sts get-caller-identity --profile "$PROFILE" &>/dev/null || \
  err "AWS credentials not configured for profile: $PROFILE"

# ── Build command ─────────────────────────────────────
SYNC_ARGS=(
  s3 sync "$LOCAL_DIR" "$S3_TARGET"
  --profile "$PROFILE"
  --no-progress
)

$DRY_RUN  && SYNC_ARGS+=("--dryrun")
$DELETE   && SYNC_ARGS+=("--delete")
[[ -n "$REGION" ]] && SYNC_ARGS+=("--region" "$REGION")
[[ ${#EXCLUDES[@]} -gt 0 ]] && SYNC_ARGS+=("${EXCLUDES[@]}")

# ── Pre-sync info ─────────────────────────────────────
LOCAL_SIZE=$(du -sh "$LOCAL_DIR" | cut -f1)
LOCAL_FILES=$(find "$LOCAL_DIR" -type f | wc -l)

echo ""
log "Starting S3 sync"
echo "  Source:  ${LOCAL_DIR}  (${LOCAL_FILES} files, ${LOCAL_SIZE})"
echo "  Target:  ${S3_TARGET}"
echo "  Profile: ${PROFILE}"
$DRY_RUN && warn "DRY RUN — no files will be uploaded"
$DELETE  && warn "--delete enabled: objects not in source will be removed from S3"
echo ""

# ── Execute ───────────────────────────────────────────
START=$(date +%s)

aws "${SYNC_ARGS[@]}" | while read -r line; do
  echo -e "  ${CYAN}→${NC} $line"
done

END=$(date +%s)
ELAPSED=$((END - START))

# ── Summary ───────────────────────────────────────────
echo ""
if $DRY_RUN; then
  log "Dry run complete — no changes made (${ELAPSED}s)"
else
  log "Sync complete ✓ (${ELAPSED}s)"
  echo ""
  echo "  Synced: ${LOCAL_FILES} files from ${LOCAL_DIR}"
  echo "  Target: ${S3_TARGET}"
  echo ""
  log "Verify with:"
  echo "  aws s3 ls ${S3_TARGET} --recursive --human-readable --profile ${PROFILE}"
fi
echo ""
