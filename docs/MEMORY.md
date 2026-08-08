# Memory

Two layers, different lifecycles, different access patterns.

| | Static | Evolving |
|---|---|---|
| **Question it answers** | How does this code work? | What are we doing, and why? |
| **Lives in** | each repo's `CLAUDE.md` | `agent-kit/memory/<key>/` |
| **Changes** | rarely | constantly |
| **Loaded** | every session, in full | index + one task folder |
| **Lifecycle** | permanent, curated | archived when the task closes |

Keeping them separate is what stops either from degrading. Durable conventions buried in a
task note are lost; task chatter in `CLAUDE.md` bloats every future session.

---

## The O(1) rule

On start, an agent reads exactly two things:

1. `memory/INDEX.md` — one row per active task
2. the folder for the current task key

Never sibling tasks. Never `archive/` unless explicitly asked.

**Why this is the important decision.** The intuitive design is "load relevant history",
and it degrades continuously — more history, more context, higher cost, worse focus. By
month three the memory system is a net negative and people quietly stop writing to it.

Constant read cost means the vault can grow for years with no effect on session cost. That
is what makes it safe to actually write things down.

Two mechanisms preserve it: the index stays compact (one row per task, archived rows
removed), and finished tasks are archived promptly.

---

## Task keys

Resolved in priority order:

1. **Ticket key** matching `[A-Z]+-\d+` in the request — any board
2. **Git branch**, with `feature/` `fix/` `chore/` stripped; use a contained ticket key if
   present, else slugify
3. **Ad-hoc** — `adhoc/<YYYY-MM-DD>-<slug>`

Folder: `memory/<KEY>-<short-slug>/`. Match a bare key against existing prefixes before
creating a new folder.

Board-agnostic on purpose. Exploratory work and hotfixes deserve memory too, and requiring
a ticket first is how they end up with none.

---

## The three files

Created **on demand when their stage begins** — never pre-created empty. A freshly planned
task contains only `plan.md`.

| File | Written by | When | Holds |
|---|---|---|---|
| `plan.md` | `@planner` | at planning | phases, acceptance criteria, files, risks |
| `progress.md` | implementing agent | first phase, then appended | what was done, decisions, blockers |
| `report.md` | `@reviewer` | first review, then appended | gate results, alignment, verdict |

Status moves `planned` → `in-progress` → `phase-N-done` → `done`, or `blocked`. Set on
every write so the index reflects reality at a glance.

---

## What memory must not contain

- **Raw diffs or file contents.** Reference by path. Pasting a file into memory means the
  next session loads a copy that is already out of date.
- **Transcripts.** Record the conclusion, not the reasoning that produced it.
- **Anything over a screen or two.** Summarise and trim.
- **Durable conventions.** Those belong in `CLAUDE.md` — see promotion below.

---

## Syncing

```bash
bash scripts/sync-memory.sh "memory(ABC-123): plan written"
```

Straight to the kit's default branch, after every write, independently of the code PR.

Notes are not code. They do not need review, and gating them on a code review cycle means
they arrive after they were useful. Committing separately means they survive their branch
being squashed or abandoned, and a teammate has your reasoning before your code merges.

The two are linked by the PR URL in the index row.

---

## Archiving, and promotion

When a task closes:

1. Final one-line outcome in `report.md`.
2. **Lessons** — what worked, what to do differently, gotchas.
3. **Promote durable lessons into the repo's `CLAUDE.md`.** If it is true for all future
   work in that repo rather than just this ticket, it does not belong in an archive nobody
   reads.
4. `git mv memory/<key> memory/archive/<key>`
5. Remove the Active row; add a one-liner under Recently archived.
6. Sync.

Step 3 is what makes this a system that learns rather than a log. Every closed task can
improve the static layer that every future session loads. Skip it and memory becomes
write-only storage — which is the state most project-memory systems are actually in.
