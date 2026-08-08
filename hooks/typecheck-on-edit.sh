#!/usr/bin/env bash
# PostToolUse hook — run the target repository's typechecker after an edit.
#
# Advisory by design: it warns, it never blocks. A type error mid-implementation
# is expected — the agent may be two edits away from resolving it. Blocking here
# would stop legitimate work; reporting here gives the agent the signal it needs.
#
# Contrast with protect-files.sh, which blocks. The difference is reversibility:
# a type error is trivially fixable, editing an applied migration is not.

set -uo pipefail

input="$(cat)"
if command -v jq >/dev/null 2>&1; then
  file_path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.path // empty')"
else
  file_path="$(printf '%s' "$input" | grep -oE '"(file_)?path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | sed 's/.*:[[:space:]]*"//; s/"$//')"
fi
[ -z "${file_path:-}" ] && exit 0

kit_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ws_root="${WORKSPACE_ROOT:-$(dirname "$kit_root")}"
config="$kit_root/agent-kit.config.yml"
[ -f "$config" ] || exit 0

rel="${file_path#"$ws_root"/}"
repo="${rel%%/*}"
[ "$repo" = "$rel" ] && exit 0

cmd="$(awk -v repo="$repo" '
  $0 ~ "^[[:space:]]*-[[:space:]]*name:[[:space:]]*"repo"[[:space:]]*$" { inblock=1; next }
  inblock && /^[[:space:]]*-[[:space:]]*name:/ { inblock=0 }
  inblock && /^[[:space:]]*typecheck:/ {
    sub(/^[[:space:]]*typecheck:[[:space:]]*/, ""); gsub(/^"|"$/, ""); print; exit
  }
' "$config" 2>/dev/null)"

[ -z "${cmd:-}" ] && exit 0

repo_dir="$ws_root/$repo"
[ -d "$repo_dir" ] || exit 0

out="$(cd "$repo_dir" && eval "$cmd" 2>&1)" || {
  echo "typecheck ($repo) reported problems:"
  printf '%s\n' "$out" | head -20
}

exit 0
