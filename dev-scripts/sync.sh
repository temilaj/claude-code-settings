#!/usr/bin/env bash
# sync.sh — copy tracked ~/.claude files into this repo

CLAUDE_DIR="$HOME/.claude"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

if [[ ! -d "$CLAUDE_DIR" ]]; then
  echo "Error: $CLAUDE_DIR not found." >&2
  exit 1
fi

mkdir -p "$REPO_DIR/scripts"

# Top-level files
cp "$CLAUDE_DIR/settings.json" "$REPO_DIR/settings.json"
cp "$CLAUDE_DIR/statusline.sh" "$REPO_DIR/scripts/statusline.sh"

# Agents dir
cp -r "$CLAUDE_DIR/agents" "$REPO_DIR/"

# Skills: skip *-workspace dirs
rm -rf "$REPO_DIR/skills"
mkdir -p "$REPO_DIR/skills"
for skill_dir in "$CLAUDE_DIR/skills"/*/; do
  [[ ! -d "$skill_dir" ]] && continue
  [[ "$skill_dir" == *-workspace* ]] && continue
  skill_name=$(basename "$skill_dir")
  dest="$REPO_DIR/skills/$skill_name"
  mkdir -p "$dest"
  [[ -f "$skill_dir/SKILL.md" ]]   && cp "$skill_dir/SKILL.md" "$dest/"
  [[ -d "$skill_dir/evals" ]]      && cp -r "$skill_dir/evals" "$dest/"
  [[ -d "$skill_dir/references" ]] && cp -r "$skill_dir/references" "$dest/"
done

echo "Sync complete."
