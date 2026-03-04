#!/usr/bin/env bash
# install.sh — one-time setup: installs the pre-commit hook

set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
HOOK="$REPO_DIR/.git/hooks/pre-commit"

cat > "$HOOK" << 'EOF'
#!/usr/bin/env bash
# Pre-commit hook: auto-sync ~/.claude into repo before each commit
REPO_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
"$REPO_DIR/sync.sh" || exit 1
git add settings.json statusline.sh agents/ skills/ 2>/dev/null || true
exit 0
EOF

chmod +x "$HOOK"
chmod +x "$REPO_DIR/sync.sh"

echo "Pre-commit hook installed at $HOOK"
echo ""
echo "Usage:"
echo "  ./sync.sh --dry-run   preview what will be synced"
echo "  ./sync.sh             sync now without committing"
echo "  git commit -m '...'   hook auto-syncs before every commit"
