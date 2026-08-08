#!/usr/bin/env bash
# Commit and push the memory vault.
#
# Memory is notes, not code. It goes straight to the kit's default branch, is
# never reviewed through a pull request, and is committed independently of any
# product-repo code change. That separation is deliberate: notes written during
# a task must survive that task's branch being squashed, rebased or abandoned,
# and a teammate should be able to pick up your reasoning before your code merges.
#
# Usage: bash scripts/sync-memory.sh "memory(ABC-123): plan written"

set -euo pipefail

MSG="${1:-memory: update}"
KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$KIT_DIR"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "not a git repository: $KIT_DIR" >&2
  exit 1
fi

DEFAULT_BRANCH="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||' || true)"
DEFAULT_BRANCH="${DEFAULT_BRANCH:-main}"
branch="$(git branch --show-current)"

if [ -n "$branch" ] && [ "$branch" != "$DEFAULT_BRANCH" ]; then
  echo "warning: on '$branch', not '$DEFAULT_BRANCH'." >&2
  echo "         Memory belongs on the default branch — committing here anyway." >&2
fi

git add memory/
if git diff --cached --quiet -- memory/; then
  echo "memory: nothing to commit."
  exit 0
fi

git commit --quiet -m "$MSG" -- memory/

if git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
  git push --quiet
  echo "memory synced: \"$MSG\" -> $branch (pushed)"
else
  echo "memory committed: \"$MSG\" -> $branch (no upstream; push manually)"
fi
