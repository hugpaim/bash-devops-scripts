#!/usr/bin/env bash
# ─────────────────────────────────────────────────────
# repo-init.sh — Init a Git repo with best-practice structure
# Usage: ./git/repo-init.sh <repo-name> [--private]
#
# Creates: README, .gitignore, .github/workflows skeleton,
#          initial commit on main branch
# ─────────────────────────────────────────────────────
set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
log()  { echo -e "${GREEN}[repo-init]${NC} $*"; }
warn() { echo -e "${YELLOW}[warn]${NC}      $*"; }
info() { echo -e "${CYAN}[info]${NC}      $*"; }

[[ $# -lt 1 ]] && { echo "Usage: $0 <repo-name>"; exit 1; }

REPO_NAME="$1"
TARGET_DIR="./${REPO_NAME}"

[[ -d "$TARGET_DIR" ]] && { warn "Directory '$TARGET_DIR' already exists. Aborting."; exit 1; }

log "Initialising repo: ${REPO_NAME}"

# ── Create structure ──────────────────────────────────
mkdir -p "${TARGET_DIR}/.github/workflows"
mkdir -p "${TARGET_DIR}/src"
mkdir -p "${TARGET_DIR}/docs"
mkdir -p "${TARGET_DIR}/scripts"
cd "$TARGET_DIR"

# ── .gitignore ────────────────────────────────────────
cat > .gitignore << 'EOF'
# Environment
.env
.env.*
!.env.example

# OS
.DS_Store
Thumbs.db

# Python
__pycache__/
*.py[cod]
.pytest_cache/
*.egg-info/
dist/
build/
.venv/
venv/

# Node
node_modules/
dist/
.next/

# Logs
*.log
logs/

# IDE
.vscode/
.idea/
*.swp
*.swo

# Terraform
.terraform/
*.tfstate
*.tfstate.backup
.terraform.lock.hcl

# Docker
docker-volumes/
EOF

# ── README ────────────────────────────────────────────
cat > README.md << EOF
# ${REPO_NAME}

> Short description of what this project does.

## Getting Started

\`\`\`bash
git clone https://github.com/hugpaim/${REPO_NAME}.git
cd ${REPO_NAME}
\`\`\`

## Usage

_Add usage instructions here._

## Contributing

1. Fork the repo
2. Create a feature branch: \`git checkout -b feat/my-feature\`
3. Commit your changes: \`git commit -m 'feat: add my feature'\`
4. Push and open a Pull Request

## License

MIT
EOF

# ── GitHub Actions skeleton ───────────────────────────
cat > .github/workflows/ci.yml << 'EOF'
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Run checks
        run: echo "Add your build/test steps here"
EOF

# ── Git init ──────────────────────────────────────────
git init -b main
git add .
git commit -m "chore: initial project structure"

log "Repo '${REPO_NAME}' initialised ✓"
echo ""
echo "  Directory:  $(pwd)"
echo "  Branch:     main"
echo "  Files:      $(git ls-files | wc -l)"
echo ""
info "Next steps:"
echo "  1. Create the remote repo on GitHub"
echo "  2. git remote add origin https://github.com/hugpaim/${REPO_NAME}.git"
echo "  3. git push -u origin main"
echo ""
