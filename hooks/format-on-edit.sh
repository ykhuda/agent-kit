#!/usr/bin/env bash
# PostToolUse hook — format and lint the file that was just edited, using the
# TARGET REPOSITORY'S OWN toolchain.
#
# Repos in a workspace rarely agree: one has prettier v2, another v3, a third
# has none and only eslint, a Python service uses ruff. Running a single global
# formatter across all of them produces churn and merge conflicts. So this hook
# detects which repo the file belongs to and runs that repo's configured command
# from agent-kit.config.yml.
#
# Advisory: never blocks. A formatter failing is not a reason to stop work.

set -uo pipefail

input="$(cat)"
if command -v jq >/dev/null 2>&1; then
  file_path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.path // empty')"
else
  file_path="$(printf '%s' "$input" | grep -oE '"(file_)?path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | sed 's/.*:[[:space:]]*"//; s/"$//')"
fi
[ -z "${file_path:-}" ] && exit 0
[ -f "$file_path" ] || exit 0

kit_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ws_root="${WORKSPACE_ROOT:-$(dirname "$kit_root")}"
config="$kit_root/agent-kit.config.yml"
[ -f "$config" ] || exit 0

# Which repo does this file live in? First path segment under the workspace root.
rel="${file_path#"$ws_root"/}"
repo="${rel%%/*}"
[ "$repo" = "$rel" ] && exit 0

# Pull the `lint:` value from that repo's block in the config.
cmd="$(awk -v repo="$repo" '
  $0 ~ "^[[:space:]]*-[[:space:]]*name:[[:space:]]*"repo"[[:space:]]*$" { inblock=1; next }
  inblock && /^[[:space:]]*-[[:space:]]*name:/ { inblock=0 }
  inblock && /^[[:space:]]*lint:/ {
    sub(/^[[:space:]]*lint:[[:space:]]*/, ""); gsub(/^"|"$/, ""); print; exit
  }
' "$config" 2>/dev/null)"

[ -z "${cmd:-}" ] && exit 0

repo_dir="$ws_root/$repo"
[ -d "$repo_dir" ] || exit 0

( cd "$repo_dir" && eval "$cmd" -- "$file_path" >/dev/null 2>&1 ) \
  || ( cd "$repo_dir" && eval "$cmd" >/dev/null 2>&1 ) \
  || echo "note: lint step for '$repo' did not complete cleanly (non-blocking)"

exit 0
