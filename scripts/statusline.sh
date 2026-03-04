#!/bin/bash

# Claude Code Status Line
# Reads JSON from stdin and outputs a formatted status line

input=$(cat)

# Extract values from JSON
model_name=$(echo "$input" | jq -r '.model.display_name')
current_dir=$(echo "$input" | jq -r '.workspace.current_dir')
output_style=$(echo "$input" | jq -r '.output_style.name // "default"')
used_percentage=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
vim_mode=$(echo "$input" | jq -r '.vim.mode // empty')
agent_name=$(echo "$input" | jq -r '.agent.name // empty')

# Build status line components
parts=()

# Model name (cyan)
parts+=("$(printf '\033[36m%s\033[0m' "$model_name")")

# Current directory basename (green)
parts+=("$(printf '\033[32m%s\033[0m' "$(basename "$current_dir")")")

# Output style (magenta) — only if not default
if [ "$output_style" != "default" ]; then
    parts+=("$(printf '\033[35m[%s]\033[0m' "$output_style")")
fi

# Context window usage (color-coded)
if [ -n "$used_percentage" ]; then
    if (( $(echo "$used_percentage > 80" | bc -l) )); then
        color='\033[31m'  # red >80%
    elif (( $(echo "$used_percentage > 50" | bc -l) )); then
        color='\033[33m'  # yellow >50%
    else
        color='\033[32m'  # green <=50%
    fi
    parts+=("$(printf "${color}ctx: %.0f%%\033[0m" "$used_percentage")")
fi

# Vim mode (yellow)
if [ -n "$vim_mode" ]; then
    parts+=("$(printf '\033[33m[%s]\033[0m' "$vim_mode")")
fi

# Agent name (blue)
if [ -n "$agent_name" ]; then
    parts+=("$(printf '\033[34m@%s\033[0m' "$agent_name")")
fi

# Join parts with a dimmed vertical bar separator
sep=" $(printf '\033[90m│\033[0m') "
first=true
for part in "${parts[@]}"; do
    if [ "$first" = true ]; then
        printf "%s" "$part"
        first=false
    else
        printf "%s%s" "$sep" "$part"
    fi
done
