#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# container-stats.sh — Live container resource usage
# Usage: ./docker/container-stats.sh [--once] [--filter <name>]
#
# Flags:
#   --once           Print once and exit (no live refresh)
#   --filter <name>  Filter containers by name substring
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'
BOLD='\033[1m'; RED='\033[0;31m'; NC='\033[0m'

ONCE=false
FILTER=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --once)            ONCE=true ;;
    --filter) shift;   FILTER="$1" ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
  shift
done

command -v docker &>/dev/null    || { echo "Docker not found"; exit 1; }
docker info &>/dev/null 2>&1     || { echo "Docker daemon not running"; exit 1; }

print_stats() {
  # Check running containers
  RUNNING=$(docker ps -q 2>/dev/null | wc -l)
  if [[ $RUNNING -eq 0 ]]; then
    echo -e "${YELLOW}No running containers.${NC}"
    return
  fi

  # Header
  printf "\n${BOLD}%-30s %-12s %-12s %-20s %-20s %-10s${NC}\n" \
    "CONTAINER" "CPU %" "MEM %" "MEM USAGE" "NET I/O" "STATUS"
  printf '%0.s─' {1..108}; echo ""

  # Stats (no-stream for snapshot)
  docker stats --no-stream --format \
    "{{.Name}}\t{{.CPUPerc}}\t{{.MemPerc}}\t{{.MemUsage}}\t{{.NetIO}}\t{{.Container}}" \
  | while IFS=$'\t' read -r name cpu mem_pct mem_usage net_io id; do

    # Apply filter
    [[ -n "$FILTER" && "$name" != *"$FILTER"* ]] && continue

    # Colour CPU
    cpu_val="${cpu//%/}"
    if (( $(echo "$cpu_val > 80" | bc -l 2>/dev/null || echo 0) )); then
      cpu_col="${RED}${cpu}${NC}"
    elif (( $(echo "$cpu_val > 50" | bc -l 2>/dev/null || echo 0) )); then
      cpu_col="${YELLOW}${cpu}${NC}"
    else
      cpu_col="${GREEN}${cpu}${NC}"
    fi

    # Container state
    state=$(docker inspect --format '{{.State.Status}}' "$id" 2>/dev/null || echo "unknown")

    printf "%-30s %-22b %-12s %-20s %-20s %-10s\n" \
      "${name:0:28}" "$cpu_col" "$mem_pct" "${mem_usage:0:18}" "${net_io:0:18}" "$state"
  done

  printf '%0.s─' {1..108}; echo ""
  echo -e "  ${CYAN}Running containers: $RUNNING${NC}  |  $(date '+%H:%M:%S')"
  echo ""
}

if $ONCE; then
  print_stats
else
  echo -e "${CYAN}Live container stats — Ctrl+C to exit${NC}"
  echo -e "Refreshing every 2 seconds...\n"
  while true; do
    clear
    echo -e "${BOLD}${CYAN}Container Stats — $(date '+%Y-%m-%d %H:%M:%S')${NC}"
    print_stats
    sleep 2
  done
fi
