#!/usr/bin/env bash
# Behavioural tests for the hooks.
#
# Hooks are the enforcement half of the safety model, so "it has valid syntax"
# is not enough — what matters is that protect-files.sh actually returns 2 for
# the paths it must block, and 0 for the paths it must not. Those two facts are
# asserted directly below against a throwaway workspace.
#
# Run: bash tools/test_hooks.sh

set -uo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

ok()   { printf '  pass  %s\n' "$1"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s  %s\n' "$1" "${2:-}"; FAIL=$((FAIL+1)); }

# expect <name> <json> <expected exit>
expect() {
  local name="$1" json="$2" want="$3" out rc
  out="$(printf '%s' "$json" | bash "$KIT_DIR/hooks/protect-files.sh" 2>&1)"
  rc=$?
  if [ "$rc" -eq "$want" ]; then ok "$name"; else bad "$name" "(exit $rc, wanted $want) $out"; fi
}

echo "protect-files.sh — allow"
expect "normal source file"          '{"tool_input":{"file_path":"/ws/api/src/orders.js"}}' 0
expect ".env.example"                '{"tool_input":{"file_path":"/ws/api/.env.example"}}' 0
expect "new migration (not on disk)" '{"tool_input":{"file_path":"/ws/api/db/migrations/20260101-add.cjs"}}' 0
expect "missing path is a no-op"     '{"tool_input":{}}' 0

echo
echo "protect-files.sh — block"
expect ".env"                 '{"tool_input":{"file_path":"/ws/api/.env"}}' 2
expect "lockfile"             '{"tool_input":{"file_path":"/ws/api/package-lock.json"}}' 2
expect "node_modules"         '{"tool_input":{"file_path":"/ws/api/node_modules/x/i.js"}}' 2
expect "git internals"        '{"tool_input":{"file_path":"/ws/api/.git/config"}}' 2
expect "build output"         '{"tool_input":{"file_path":"/ws/api/dist/bundle.js"}}' 2
expect "generated artefact"   '{"tool_input":{"file_path":"/ws/api/swagger/build/api.yaml"}}' 2
expect "private key"          '{"tool_input":{"file_path":"/ws/deploy/id_rsa"}}' 2
expect "alternate .path key"  '{"tool_input":{"path":"/ws/api/.env"}}' 2

echo
echo "protect-files.sh — the immutability rule"
TMP="$(mktemp -d)"
mkdir -p "$TMP/db/migrations"
printf 'x\n' > "$TMP/db/migrations/001-init.cjs"
expect "EXISTING migration is blocked" "{\"tool_input\":{\"file_path\":\"$TMP/db/migrations/001-init.cjs\"}}" 2
expect "sibling NEW migration allowed" "{\"tool_input\":{\"file_path\":\"$TMP/db/migrations/002-next.cjs\"}}" 0

echo
echo "format / typecheck hooks — repo resolution"
WS="$(mktemp -d)/workspace"
mkdir -p "$WS/backend-api/src" "$WS/web-frontend/src"
cp -r "$KIT_DIR" "$WS/agent-kit"
touch "$WS/backend-api/src/a.js" "$WS/web-frontend/src/b.ts"
PROOF="$(mktemp)"

cat > "$WS/agent-kit/agent-kit.config.yml" <<EOF
workspace_root: ""
repos:
  - name: backend-api
    lint: "echo BACKEND_LINT >> $PROOF; true"
    typecheck: ""
  - name: web-frontend
    lint: "echo WEB_LINT >> $PROOF; true"
    typecheck: "echo WEB_TYPECHECK >> $PROOF; true"
EOF

run_hook() {
  printf '{"tool_input":{"file_path":"%s"}}' "$2" \
    | WORKSPACE_ROOT="$WS" bash "$WS/agent-kit/hooks/$1.sh" >/dev/null 2>&1
}

: > "$PROOF"
run_hook format-on-edit "$WS/backend-api/src/a.js"
run_hook format-on-edit "$WS/web-frontend/src/b.ts"
grep -q BACKEND_LINT "$PROOF" && ok "backend file runs backend lint" || bad "backend lint not run"
grep -q WEB_LINT     "$PROOF" && ok "web file runs web lint"         || bad "web lint not run"

: > "$PROOF"
run_hook typecheck-on-edit "$WS/backend-api/src/a.js"
[ ! -s "$PROOF" ] && ok "no typecheck declared is skipped" || bad "ran an undeclared typecheck"
run_hook typecheck-on-edit "$WS/web-frontend/src/b.ts"
grep -q WEB_TYPECHECK "$PROOF" && ok "declared typecheck runs" || bad "declared typecheck did not run"

echo
echo "robustness"
for h in format-on-edit typecheck-on-edit; do
  if echo 'not json' | WORKSPACE_ROOT="$WS" bash "$WS/agent-kit/hooks/$h.sh" >/dev/null 2>&1; then
    ok "$h survives malformed input"
  else
    bad "$h errored on malformed input"
  fi
done

rm -rf "$TMP" "$WS" "$PROOF" 2>/dev/null || true

echo
if [ "$FAIL" -eq 0 ]; then
  echo "OK — $PASS checks passed"
  exit 0
fi
echo "FAIL — $FAIL of $((PASS+FAIL)) checks failed"
exit 1
