#!/usr/bin/env bash
# PreToolUse hook — block edits to files an agent must never hand-edit.
#
# Exit 2 blocks the tool call. Exit 0 allows it.
#
# This is the deterministic half of the safety model. The agent definitions ASK
# agents not to touch these paths; this ENFORCES it. Instruction alone is a
# probability — a model that has reasoned itself into a corner will edit a
# migration "just this once". A non-zero exit code will not.

set -euo pipefail

input="$(cat)"

# The hook receives the tool call as JSON on stdin. Prefer jq; fall back to a
# grep so the hook still works on a machine without jq installed.
if command -v jq >/dev/null 2>&1; then
  file_path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.path // empty')"
else
  file_path="$(printf '%s' "$input" | grep -oE '"(file_)?path"[[:space:]]*:[[:space:]]*"[^"]*"' | head -1 | sed 's/.*:[[:space:]]*"//; s/"$//')"
fi

[ -z "${file_path:-}" ] && exit 0

block() {
  echo "BLOCKED: $1"
  echo "  path: $file_path"
  echo "  If this is genuinely intended, do it manually, outside the agent."
  exit 2
}

# --- allowlist, checked first -------------------------------------------------
case "$file_path" in
  *.env.example|*.env.*.example|*.env.sample) exit 0 ;;
esac

# --- applied migrations are immutable ----------------------------------------
# Creating a NEW migration is allowed; editing one that already exists is not.
# The existence check is the whole rule: if the file is on disk, it may already
# have run somewhere, and editing it makes environments diverge silently.
case "$file_path" in
  */migrations/*|*/migrate/*|*/alembic/versions/*)
    if [ -f "$file_path" ]; then
      block "applied migrations are immutable — add a new migration instead"
    fi
    ;;
esac

# --- generated artefacts — regenerate, never hand-edit ------------------------
case "$file_path" in
  */openapi/build/*|*/swagger/build/*|*.generated.*|*_pb2.py|*.pb.go)
    block "generated artefact — re-run its generator instead" ;;
esac

# --- secrets, lockfiles, VCS internals, build output, dependencies ------------
for pat in \
  "/.env" "/.env.local" "/.env.production" "/.env.development.local" \
  "/secrets/" "/.aws/" "/.ssh/" "id_rsa" ".pem" \
  "package-lock.json" "yarn.lock" "pnpm-lock.yaml" "poetry.lock" "Cargo.lock" \
  "/.git/" "/node_modules/" "/vendor/" "/dist/" "/build/" "/coverage/" "/__pycache__/"
do
  case "$file_path" in
    *"$pat"*) block "protected path (matched: $pat)" ;;
  esac
done

# --- project-specific additions from agent-kit.config.yml --------------------
# Minimal parse of the `protected_paths:` block — no YAML dependency.
config="${WORKSPACE_ROOT:-$(dirname "$(dirname "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)")")}/agent-kit/agent-kit.config.yml"
if [ -f "$config" ]; then
  while IFS= read -r extra; do
    [ -z "$extra" ] && continue
    case "$file_path" in
      *"$extra"*) block "protected path from agent-kit.config.yml (matched: $extra)" ;;
    esac
  done < <(awk '/^protected_paths:/{f=1;next} /^[a-zA-Z_]+:/{f=0} f && /^[[:space:]]*-[[:space:]]/{gsub(/^[[:space:]]*-[[:space:]]*"?|"?[[:space:]]*$/,""); print}' "$config" 2>/dev/null || true)
fi

exit 0
