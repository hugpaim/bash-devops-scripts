#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# ec2-list.sh — List EC2 instances across AWS regions
# Usage: ./aws/ec2-list.sh [--region <region>] [--state <state>] [--profile <profile>]
#
# Examples:
#   ./aws/ec2-list.sh
#   ./aws/ec2-list.sh --region eu-west-1
#   ./aws/ec2-list.sh --state running
#   ./aws/ec2-list.sh --profile production
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'
BOLD='\033[1m'; RED='\033[0;31m'; NC='\033[0m'

REGION=""
STATE_FILTER=""
PROFILE="${AWS_PROFILE:-default}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --region)  shift; REGION="$1" ;;
    --state)   shift; STATE_FILTER="$1" ;;
    --profile) shift; PROFILE="$1" ;;
    *) echo "Unknown flag: $1"; exit 1 ;;
  esac
  shift
done

command -v aws &>/dev/null || { echo "AWS CLI not found. Install: https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html"; exit 1; }
aws sts get-caller-identity --profile "$PROFILE" &>/dev/null || { echo "AWS credentials not configured. Run: aws configure"; exit 1; }

ACCOUNT=$(aws sts get-caller-identity --profile "$PROFILE" --query Account --output text)

# ── Regions to scan ───────────────────────────────────
if [[ -n "$REGION" ]]; then
  REGIONS=("$REGION")
else
  echo -e "${CYAN}Fetching active regions...${NC}"
  mapfile -t REGIONS < <(
    aws ec2 describe-regions \
      --profile "$PROFILE" \
      --query 'Regions[].RegionName' \
      --output text \
    | tr '\t' '\n' | sort
  )
fi

# ── Query each region ─────────────────────────────────
TOTAL=0

echo ""
echo -e "${BOLD}AWS Account: ${GREEN}${ACCOUNT}${NC}  |  Profile: ${CYAN}${PROFILE}${NC}"
echo ""
printf "${BOLD}%-20s %-20s %-14s %-14s %-16s %-16s${NC}\n" \
  "REGION" "NAME" "ID" "TYPE" "PRIVATE IP" "STATE"
printf '%0.s─' {1..104}; echo ""

for r in "${REGIONS[@]}"; do
  FILTER="Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down"
  [[ -n "$STATE_FILTER" ]] && FILTER="Name=instance-state-name,Values=${STATE_FILTER}"

  INSTANCES=$(aws ec2 describe-instances \
    --profile "$PROFILE" \
    --region "$r" \
    --filters "$FILTER" \
    --query 'Reservations[*].Instances[*].{
      Name: Tags[?Key==`Name`]|[0].Value,
      ID: InstanceId,
      Type: InstanceType,
      IP: PrivateIpAddress,
      State: State.Name
    }' \
    --output json 2>/dev/null | jq -r '.[][] | [.Name//"(no name)", .ID, .Type, .IP//"—", .State] | @tsv' || true)

  [[ -z "$INSTANCES" ]] && continue

  while IFS=$'\t' read -r name id type ip state; do
    # Colour by state
    case "$state" in
      running)  state_col="${GREEN}${state}${NC}" ;;
      stopped)  state_col="${YELLOW}${state}${NC}" ;;
      *)        state_col="${RED}${state}${NC}" ;;
    esac
    printf "%-20s %-20s %-14s %-14s %-16s %-25b\n" \
      "$r" "${name:0:18}" "$id" "$type" "$ip" "$state_col"
    ((TOTAL++))
  done <<< "$INSTANCES"
done

printf '%0.s─' {1..104}; echo ""
echo -e "  ${CYAN}Total instances: ${BOLD}${TOTAL}${NC}"
echo ""
