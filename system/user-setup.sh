#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# user-setup.sh — Provision a new Linux user
# Usage: sudo ./system/user-setup.sh <username> [--sudo]
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log()  { echo -e "${GREEN}[user-setup]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}       $*"; }
err()  { echo -e "${RED}[error]${NC}      $*" >&2; exit 1; }

# ── Args ──────────────────────────────────────────────
[[ $EUID -ne 0 ]] && err "Run as root: sudo $0 <username> [--sudo]"
[[ $# -lt 1 ]]   && err "Usage: $0 <username> [--sudo]"

USERNAME="$1"
GRANT_SUDO=false
[[ "${2:-}" == "--sudo" ]] && GRANT_SUDO=true

# ── Validate username ─────────────────────────────────
[[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || err "Invalid username: $USERNAME"

if id "$USERNAME" &>/dev/null; then
  warn "User '$USERNAME' already exists — skipping creation"
else
  log "Creating user: $USERNAME"
  useradd -m -s /bin/bash "$USERNAME"
  log "Setting password (you will be prompted)..."
  passwd "$USERNAME"
fi

# ── Sudo ──────────────────────────────────────────────
if $GRANT_SUDO; then
  log "Granting sudo access..."
  usermod -aG sudo "$USERNAME"
  # Passwordless sudo for CI/automation — comment out for stricter envs
  echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$USERNAME"
  chmod 440 "/etc/sudoers.d/$USERNAME"
  log "Sudo granted ✓"
fi

# ── SSH key ───────────────────────────────────────────
SSH_DIR="/home/$USERNAME/.ssh"
AUTH_KEYS="$SSH_DIR/authorized_keys"

if [[ ! -d "$SSH_DIR" ]]; then
  log "Creating .ssh directory..."
  mkdir -p "$SSH_DIR"
  chmod 700 "$SSH_DIR"
  chown "$USERNAME:$USERNAME" "$SSH_DIR"
fi

log "Generating Ed25519 SSH key pair..."
sudo -u "$USERNAME" ssh-keygen -t ed25519 -C "$USERNAME@$(hostname)" -f "$SSH_DIR/id_ed25519" -N ""
chmod 600 "$SSH_DIR/id_ed25519"
chmod 644 "$SSH_DIR/id_ed25519.pub"

touch "$AUTH_KEYS"
chmod 600 "$AUTH_KEYS"
chown -R "$USERNAME:$USERNAME" "$SSH_DIR"

# ── Harden SSH defaults ───────────────────────────────
SSHD_CONF="/etc/ssh/sshd_config"
if [[ -f "$SSHD_CONF" ]]; then
  log "Checking SSH daemon config..."
  grep -q "^PasswordAuthentication no" "$SSHD_CONF" || \
    warn "Consider setting 'PasswordAuthentication no' in $SSHD_CONF"
  grep -q "^PermitRootLogin no" "$SSHD_CONF" || \
    warn "Consider setting 'PermitRootLogin no' in $SSHD_CONF"
fi

# ── Summary ───────────────────────────────────────────
echo ""
log "User '$USERNAME' provisioned successfully ✓"
echo ""
echo "  Home:        /home/$USERNAME"
echo "  Shell:       /bin/bash"
echo "  Sudo:        $GRANT_SUDO"
echo "  SSH privkey: $SSH_DIR/id_ed25519"
echo "  SSH pubkey:  $SSH_DIR/id_ed25519.pub"
echo ""
echo "  Public key content:"
cat "$SSH_DIR/id_ed25519.pub"
echo ""
warn "Add the public key to authorized_keys on target servers:"
echo "  ssh-copy-id -i $SSH_DIR/id_ed25519.pub $USERNAME@<target-host>"
echo ""
