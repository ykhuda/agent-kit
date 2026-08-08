#!/usr/bin/env bash
# Link agent-kit into every repository in the workspace.
#
# Each repo gets .claude/{agents,skills,hooks} as symlinks into this kit, so a
# `git pull` here updates every repo at once. The symlinks are local setup and
# are gitignored — they never appear in a pull request.
#
# Usage:
#   bash scripts/install.sh                 # auto-detect sibling repos
#   bash scripts/install.sh api web worker  # explicit list

set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT_NAME="$(basename "$KIT_DIR")"
WS_ROOT="${WORKSPACE_ROOT:-$(dirname "$KIT_DIR")}"

echo "kit:       $KIT_DIR"
echo "workspace: $WS_ROOT"
echo

if [ $# -gt 0 ]; then
  repos=("$@")
else
  repos=()
  for d in "$WS_ROOT"/*/; do
    name="$(basename "$d")"
    [ "$name" = "$KIT_NAME" ] && continue
    [ -d "$d/.git" ] && repos+=("$name")
  done
fi

if [ ${#repos[@]} -eq 0 ]; then
  echo "No sibling git repositories found under $WS_ROOT."
  echo "Pass them explicitly:  bash scripts/install.sh repo-a repo-b"
  exit 1
fi

link_into() {
  local target_dir="$1" prefix="$2" label="$3"
  mkdir -p "$target_dir/.claude"
  for part in agents skills hooks; do
    ln -sfn "$prefix/$part" "$target_dir/.claude/$part"
  done
  # Keep the symlinks out of git.
  touch "$target_dir/.gitignore"
  for p in ".claude/agents" ".claude/skills" ".claude/hooks" ".claude/settings.local.json"; do
    grep -qxF "$p" "$target_dir/.gitignore" 2>/dev/null || echo "$p" >> "$target_dir/.gitignore"
  done
  echo "  linked  $label"
}

echo "Linking into repositories:"
for repo in "${repos[@]}"; do
  dir="$WS_ROOT/$repo"
  if [ ! -d "$dir" ]; then
    echo "  skip    $repo (not found)"
    continue
  fi
  link_into "$dir" "../../$KIT_NAME" "$repo"
done

echo
echo "Linking at the workspace root (for cross-repo planning):"
link_into "$WS_ROOT" "../$KIT_NAME" "$(basename "$WS_ROOT")"

if [ ! -f "$KIT_DIR/agent-kit.config.yml" ]; then
  cp "$KIT_DIR/agent-kit.config.example.yml" "$KIT_DIR/agent-kit.config.yml"
  echo
  echo "Created agent-kit.config.yml from the example — edit it to describe your repos."
fi

cat <<'NEXT'

Done. Next:
  1. Edit agent-kit.config.yml with your repositories and their lint/test commands.
  2. Add the hooks block from hooks/README.md to the .claude/settings.json where
     you start sessions.
  3. Verify with:  bash scripts/doctor.sh
NEXT
