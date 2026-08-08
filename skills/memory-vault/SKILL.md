---
name: memory-vault
description: |
  Read and write the per-task project memory in memory/. Use at the START of feature or bug
  work to load prior context, and AFTER meaningful progress to record decisions, status and
  reports. Board-agnostic — works with any ticket key, git branch, or ad-hoc task.
---

# Memory Vault

Persistent memory for work in progress, shared across every repo in the workspace and
across the team through git.

This is the **evolving** layer — "what we are doing and why". It is separate from the
**static** layer (each repo's `CLAUDE.md` — "how the code works"). Do not mix them.

---

## Golden rule: never load all memory

On start you read exactly **two things**: `memory/INDEX.md` (small) and the **one** task
folder for the current key. You never read other tasks' folders, and never `archive/`
unless explicitly asked.

This is what makes the read cost **O(1) in the size of the vault**. A memory system that
grows linearly with history gets slower, more expensive and less focused every week until
people stop using it. This one does not.

---

## 1. Resolve the task key

In priority order:

1. **Explicit ticket key** in the request matching `[A-Z]+-\d+` (any board). Use it.
2. **Current git branch** — strip a leading `feature/`, `fix/`, `chore/`. If what remains
   contains a ticket key, use that; otherwise slugify it.
3. **Ad-hoc** — `adhoc/<YYYY-MM-DD>-<short-slug>` built from the task description.

The folder is `memory/<KEY>-<short-slug>/`. Match a bare key against existing folder
prefixes before creating a new one.

## 2. Read protocol (start of work)

1. Read `memory/INDEX.md`.
2. If a folder for the key exists, read its `plan.md`, `progress.md`, `report.md` —
   whichever exist. That is your working context. Do not read sibling tasks.
3. If no folder exists, this is new work; create one at planning time.

## 3. Write protocol

Files are **created on demand when their stage begins** — never pre-created empty. Copy the
matching file from `memory/_TEMPLATE/` and substitute every placeholder. A freshly planned
task therefore contains only `plan.md`.

- **`plan.md`** — written by `@planner`. Phases, acceptance criteria, files, risks.
  Reference files by path; **never paste file contents or diffs.**
- **`progress.md`** — created by the implementing agent when the first phase starts, then
  appended per phase. What was done, decisions, what remains, blockers. Newest on top.
- **`report.md`** — created by `@reviewer` at the first review, appended per phase.
  Gate results and verdict.

After any write, update the row in `INDEX.md`: key, ticket link, status, date, one-line
summary.

## 3b. Sync after every write

Memory is notes, not code. It does not ride a feature branch and does not wait for review:

```bash
bash "$WORKSPACE_ROOT/agent-kit/scripts/sync-memory.sh" "memory(<KEY>): <what changed>"
```

This is independent of the code PR. Memory is shared the moment it is pushed, and survives
a branch being squashed, rebased or deleted. Link the two by storing the PR URL in the
`INDEX.md` row.

## 4. Status values

`planned` → `in-progress` → `phase-N-done` → `done`, or `blocked`.
Set it on every write so the index reflects reality at a glance.

## 5. Archive protocol

When a task is merged or closed:

1. Write a final one-line outcome in `report.md`.
2. **Capture lessons.** Add a short `## Lessons` block: what worked, what to do differently,
   any gotcha worth remembering.
3. **Promote durable lessons.** If a lesson is true for all future work in that repo — not
   just this ticket — move it into the repo's `CLAUDE.md` instead of leaving it buried in
   the archive. This is the mechanism by which the static layer improves over time. Without
   it, memory is write-only.
4. `git mv memory/<KEY-folder> memory/archive/<KEY-folder>`
5. In `INDEX.md`, remove the Active row and add a one-liner under Recently archived.
6. Sync.

Archived folders are **not** read automatically. That is what keeps the working set small.

## 6. Anti-bloat checklist

- Index plus one task folder — never the whole vault.
- No raw diffs, no pasted file bodies. Paths and conclusions only.
- Record conclusions, not transcripts.
- Trim any note that grows past a screen or two.
- Archive finished tasks promptly.
