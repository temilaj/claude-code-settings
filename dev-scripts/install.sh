#!/usr/bin/env bash
# install.sh — one-time setup

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

chmod +x "$REPO_DIR/sync.sh"

echo "Setup complete."
echo ""
echo "Usage:"
echo "  ./sync.sh             sync ~/.claude files into this repo"
echo "  git add -p            stage what you want"
echo "  git commit -m '...'   commit and push manually"
