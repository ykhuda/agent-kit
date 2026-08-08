---
name: daily-status
description: |
  Generate a status report from commits across every repository in the workspace, grouped by
  branch and filtered of noise. Use when asked for a daily status, standup summary, or what
  shipped on a given day. Accepts an optional date, defaulting to today.
---

# Daily Status

A cross-repo view of what actually landed, assembled from git rather than from memory.

## Arguments

An optional date as `YYYY-MM-DD`. Defaults to today.

## Workflow

For each repository under `$WORKSPACE_ROOT`, in parallel:

1. `git fetch --all --quiet` so remote branches are current.
2. List branches, excluding the long-lived ones (`main`, `master`, `develop`, `staging`)
   and `HEAD`.
3. For each branch, collect non-merge commits authored on the target date.
4. Deduplicate by commit hash across branches — the same commit appears on every branch that
   contains it.

## Filter out noise

Skip commits that are:

- version bumps whose entire message is a version number
- messages beginning "merge", "after merge", or "index on " (stash artefacts)
- changes touching only lockfiles or generated output
- empty or whitespace-only messages

The value of this report is inversely proportional to how much of it the reader has to skip.

## Group and label

Group by repository, then by branch. Derive a readable feature name from the branch: strip
the `feature/` prefix, keep the ticket key, and turn the slug into words.

## Output

```
# Status — 2026-08-08

## backend-api
### ABC-123 — order cancellation  (feature/ABC-123)
- feat(orders): add cancellation endpoint
- test(orders): cover cancellation state transitions

## web-frontend
### ABC-123 — order cancellation  (feature/ABC-123)
- feat(orders): add cancel action to order detail

_No activity: worker_
```

End with a one-line summary: how many commits, across how many repos and branches. If there
was no activity anywhere, say that in one line rather than printing empty sections.
