#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# port-check.sh — Test TCP connectivity to host:port
# Usage: ./utils/port-check.sh <host> <port> [--timeout <s>] [--retry <n>]
#
# Flags:
#   --timeout <s>  Connection timeout in seconds (default: 3)
#   --retry <n>    Number of retries (default: 1)
#   --watch        Keep checking every 5s until port opens
#
# Examples:
#   ./utils/port-check.sh google.com 443
#   ./utils/port-check.sh 10.0.0.5 5432 --timeout 5 --retry 3
#   ./utils/port-check.sh myserver.com 8080 --watch
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; CYAN='\033[0;36m'; NC='\033[0m'

[[ $# -lt 2 ]] && { echo "Usage: $0 <host> <port> [--timeout <s>] [--retry <n>] [--watch]"; exit 1; }

HOST="$1"; shift
PORT="$1"; shift
TIMEOUT=3
RETRY=1
WATCH=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --timeout) shift; TIMEOUT="$1" ;;
    --retry)   shift; RETRY="$1" ;;
    --watch)   WATCH=true ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
  shift
done

# ── Validate port ─────────────────────────────────────
[[ "$PORT" =~ ^[0-9]+$ ]] && [[ "$PORT" -ge 1 ]] && [[ "$PORT" -le 65535 ]] \
  || { echo -e "${RED}Invalid port: $PORT (must be 1–65535)${NC}"; exit 1; }

check_port() {
  local host="$1" port="$2" timeout="$3"
  if command -v nc &>/dev/null; then
    nc -z -w "$timeout" "$host" "$port" 2>/dev/null
  else
    # Fallback: bash /dev/tcp
    (timeout "$timeout" bash -c "echo >/dev/tcp/${host}/${port}") 2>/dev/null
  fi
}

do_check() {
  local attempt=1
  while [[ $attempt -le $RETRY ]]; do
    local start end elapsed
    start=$(date +%s%3N)

    if check_port "$HOST" "$PORT" "$TIMEOUT"; then
      end=$(date +%s%3N)
      elapsed=$((end - start))
      echo -e "  ${GREEN}✓ OPEN${NC}   ${HOST}:${PORT}  (${elapsed}ms)"
      return 0
    else
      end=$(date +%s%3N)
      if [[ $attempt -lt $RETRY ]]; then
        echo -e "  ${YELLOW}✗ attempt ${attempt}/${RETRY} failed — retrying...${NC}"
        sleep 1
      else
        echo -e "  ${RED}✗ CLOSED/UNREACHABLE${NC}   ${HOST}:${PORT}  (timeout: ${TIMEOUT}s)"
      fi
    fi
    ((attempt++))
  done
  return 1
}

# ── DNS resolution check ──────────────────────────────
if ! getent hosts "$HOST" &>/dev/null && ! [[ "$HOST" =~ ^[0-9.]+$ ]]; then
  echo -e "${YELLOW}Warning: '$HOST' could not be resolved via DNS${NC}"
fi

echo ""
echo -e "${CYAN}Checking TCP connectivity: ${HOST}:${PORT}${NC}"
echo -e "  Timeout: ${TIMEOUT}s  |  Retries: ${RETRY}"
echo ""

if $WATCH; then
  echo -e "${CYAN}Watch mode — checking every 5s. Ctrl+C to stop.${NC}\n"
  while true; do
    TIMESTAMP=$(date '+%H:%M:%S')
    printf "[%s] " "$TIMESTAMP"
    if do_check; then
      echo ""
      echo -e "${GREEN}Port is now open!${NC}"
      exit 0
    fi
    sleep 5
  done
else
  if do_check; then
    echo ""
    exit 0
  else
    echo ""
    exit 1
  fi
fi
