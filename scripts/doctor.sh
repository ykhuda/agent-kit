#!/usr/bin/env bash
# Verify an agent-kit installation. Reports problems; changes nothing.

set -uo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT_NAME="$(basename "$KIT_DIR")"
WS_ROOT="${WORKSPACE_ROOT:-$(dirname "$KIT_DIR")}"

problems=0
ok()   { printf '  ok    %s\n' "$1"; }
warn() { printf '  warn  %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; problems=$((problems+1)); }

echo "agent-kit doctor"
echo "  kit:       $KIT_DIR"
echo "  workspace: $WS_ROOT"
echo

echo "Structure"
for d in agents skills hooks memory scripts tools docs; do
  [ -d "$KIT_DIR/$d" ] && ok "$d/" || bad "$d/ is missing"
done
[ -f "$KIT_DIR/memory/INDEX.md" ] && ok "memory/INDEX.md" || bad "memory/INDEX.md is missing"

echo
echo "Configuration"
if [ -f "$KIT_DIR/agent-kit.config.yml" ]; then
  ok "agent-kit.config.yml present"
else
  warn "agent-kit.config.yml missing — copy it from the example (hooks will no-op)"
fi

echo
echo "Hooks"
for h in protect-files format-on-edit typecheck-on-edit; do
  f="$KIT_DIR/hooks/$h.sh"
  if [ ! -f "$f" ]; then bad "hooks/$h.sh is missing"
  elif [ ! -x "$f" ]; then bad "hooks/$h.sh is not executable (chmod +x)"
  elif bash -n "$f" 2>/dev/null; then ok "hooks/$h.sh"
  else bad "hooks/$h.sh has a syntax error"
  fi
done
command -v jq >/dev/null 2>&1 && ok "jq available" || warn "jq not installed — hooks fall back to grep parsing"

echo
echo "Definitions"
if command -v python3 >/dev/null 2>&1; then
  if python3 "$KIT_DIR/tools/validate_definitions.py" --root "$KIT_DIR" >/tmp/agent-kit-validate.txt 2>&1; then
    ok "$(tail -1 /tmp/agent-kit-validate.txt | sed 's/^ *//')"
  else
    bad "definition validation failed:"
    sed 's/^/        /' /tmp/agent-kit-validate.txt
  fi
else
  warn "python3 not found — cannot validate definitions"
fi

echo
echo "Linked repositories"
found=0
for d in "$WS_ROOT"/*/; do
  name="$(basename "$d")"
  [ "$name" = "$KIT_NAME" ] && continue
  [ -d "$d/.git" ] || continue
  found=$((found+1))
  if [ -L "$d/.claude/agents" ] && [ -e "$d/.claude/agents" ]; then
    ok "$name"
  elif [ -L "$d/.claude/agents" ]; then
    bad "$name has a broken .claude/agents symlink"
  else
    warn "$name is not linked — run scripts/install.sh"
  fi
done
[ "$found" -eq 0 ] && warn "no sibling git repositories found under $WS_ROOT"

echo
if [ "$problems" -eq 0 ]; then
  echo "No problems found."
else
  echo "$problems problem(s) found."
fi
exit $(( problems > 0 ? 1 : 0 ))
