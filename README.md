# agent-kit

A shared, version-controlled multi-agent engineering system for a multi-repository
workspace — agents, skills, deterministic guardrails, and a persistent memory layer whose
read cost does not grow with history.

Stack-agnostic. Everything repo-specific lives in one config file.

```
agent-kit/
├── agents/     9 agents, each with permission scoped to its blast radius
├── skills/     9 reusable skills — encoded conventions, loaded on demand
├── hooks/      3 shell hooks that enforce what prompts only request
├── memory/     Two-layer project memory with an O(1) read policy
├── scripts/    install · sync-memory · doctor
└── tools/      Schema validator for every definition, with tests
```

---

## The problem this solves

Agent tooling usually fails in one of four ways, and none of them are model problems:

1. **The agent does the wrong thing well.** Effort goes into a wrong approach because nobody
   checked the approach before implementation started.
2. **Context rots.** Project memory grows, every session loads more of it, and the thing
   meant to make agents smarter makes them slower and vaguer instead.
3. **A prompt is treated as a guarantee.** "Don't edit migrations" is a request. A model
   that has reasoned itself into a corner will edit the migration.
4. **Capability is uniform.** Every agent gets the same tools and runs until it stops, so
   the cheapest task and the most dangerous one have the same blast radius.

agent-kit is four answers to those, and each one is a structural choice rather than a
better prompt.

---

## Four design decisions

### 1. The human checkpoint sits before implementation, not after

```
@planner  →  ⏸ HUMAN CHECKPOINT  →  domain agent  →  @reviewer  →  repeat per phase
```

The planner writes a phased plan into memory and **stops**. No code is written until a
human approves the approach.

This is the highest-leverage moment in the workflow. Reviewing a diff means judging work
that has already been paid for; reviewing a plan costs minutes and changes the direction of
everything that follows. Code review catches defects. It rarely catches "this shouldn't
have been built this way", because by then the cost of saying so is too high.

Effort is scaled deliberately: trivial edits skip the ceremony entirely — the planner is
instructed not to manufacture phases — while migrations, money and cross-repo work trigger
deeper analysis with a mandatory specific risks section.

### 2. Memory is two layers, and the read cost is O(1)

| Layer | Lives in | Holds | Read policy |
|---|---|---|---|
| **Static** — how the code works | each repo's `CLAUDE.md` | conventions, structure, integration points | loaded every session, kept lean |
| **Evolving** — what we're doing and why | `memory/<task>/` | `plan.md` → `progress.md` → `report.md` | **index + exactly one task folder** |

On start, an agent reads a compact index and the single folder for the current task. Never
the whole vault, never the archive. Context cost stays **constant regardless of how much
history has accumulated** — which is what stops a memory system decaying into a liability
by month three.

Two more properties matter:

- **Memory commits independently of code.** It goes straight to the kit's default branch,
  not onto a feature branch. Notes survive their branch being squashed or abandoned, and a
  teammate picks up your reasoning before your code merges.
- **Lessons get promoted.** On archive, a task records what it learned; anything that is a
  durable convention rather than a one-off moves into the repo's `CLAUDE.md`. Episodic
  memory feeds semantic memory, so the static layer measurably improves as work completes.
  Without that step, memory is write-only.

### 3. Permission is scoped to blast radius, and bounded by construction

| Agent | Permission | Tools | Turns | Why it is safe |
|---|---|---|---|---|
| `@context-gatherer` | `bypassPermissions` | read-only | 20 | Elevated permission is harmless because it **cannot write** |
| `@planner` / `@reviewer` | `default` | write to memory only | 25 | Produce plans and reports, never feature code |
| `@api-developer` | `acceptEdits` | full write | 30 | Real blast radius — bounded by turns and by working inside existing conventions |
| `@commit-message` | `default` | read-only | 5 | Cheapest model, tightest bound, smallest job |

Two things fall out of this table:

- **`maxTurns` solves loop termination and cost control structurally**, not by hoping the
  model stops.
- **Model tiering is policy**: `haiku` where the job is mechanical, `sonnet` where reasoning
  depth is needed. Paying for deep reasoning on commit messages is waste.

Agents are also defined by what they must **refuse**. The planner does not write feature
code. The reviewer does not implement. The performance skill flags and never fixes. The
migration skill authors and never runs.

### 4. Every instruction is paired with enforcement

Prompts express intent. Hooks make it true.

| Instruction (in a definition) | Enforcement (deterministic) |
|---|---|
| "Never edit an applied migration" | `protect-files.sh` blocks the write if the file exists on disk |
| "Never touch secrets or lockfiles" | same hook, exit code 2 |
| "Follow the repo's formatting" | `format-on-edit.sh` runs that repo's own formatter |
| "Keep types valid" | `typecheck-on-edit.sh` reports, non-blocking |

Blocking versus advisory is decided by **reversibility**: editing an applied migration can
silently diverge environments, so it blocks; a type error mid-implementation is expected and
trivially fixable, so it warns. Not everything automatable should be able to stop you.

The same principle covers the definitions themselves. `tools/validate_definitions.py`
type-checks every agent and skill in CI and **fails the build** on unsafe combinations:

```
error: agents/shared/x.md: SAFETY: permissionMode 'bypassPermissions' combined with
       write tools ['Write']. Elevated permission is only acceptable for read-only agents.
error: agents/backend/y.md: SAFETY: write-capable agent with maxTurns 90 exceeds
       write cap 40.
```

A definition is a prompt, so nothing about it fails at compile time. That is exactly why it
needs a schema.

---

## Install

Clone alongside your repositories:

```
workspace/
├── backend-api/
├── web-frontend/
├── worker/
└── agent-kit/     ← here
```

```bash
cd workspace/agent-kit
bash scripts/install.sh          # links .claude/{agents,skills,hooks} into each repo
cp agent-kit.config.example.yml agent-kit.config.yml
$EDITOR agent-kit.config.yml     # describe your repos and their lint/test commands
bash scripts/doctor.sh           # verify
```

The symlinks are local, gitignored setup — they never appear in a pull request. One
`git pull` in the kit updates every repo on that machine at once.

The sibling layout matters: agents resolve cross-repo paths from it, which is what makes
planning a change that spans three repositories possible from a single session.

---

## Use

```
@planner plan ABC-123 (order cancellation)
Scope: backend-api + web-frontend

    → writes memory/ABC-123-order-cancellation/plan.md
    → stops and asks you to approve

@api-developer implement Phase 1 of ABC-123
@reviewer review Phase 1 of ABC-123

    → repeat per phase, then:

@commit-message
```

A full worked example, including what lands in memory at each step, is in
[`examples/walkthrough.md`](examples/walkthrough.md).

---

## Agents

| Agent | Model | Does | Refuses |
|---|---|---|---|
| `@planner` | sonnet | Phased plan → memory → checkpoint | Writing feature code |
| `@reviewer` | sonnet | Gates, plan alignment, verdict | Implementing features |
| `@context-gatherer` | sonnet | Parallel cross-repo context map | Writing anything |
| `@prompt-author` | sonnet | Turns a vague request into a usable prompt | Implementing |
| `@commit-message` | haiku | Conventional commit from staged diff | Running `git commit` |
| `@api-developer` | sonnet | Backend feature end to end | Running migrations; crossing phase boundaries |
| `@ui-component` | sonnet | Components, styling, accessibility | Data fetching in presentation |
| `@state-manager` | sonnet | Store, selectors, API wiring | Business logic that belongs server-side |
| `@debugger` | sonnet | Root cause + minimal fix + regression test | Fixing symptoms; drive-by refactors |

## Skills

Loaded on demand by the agents that declare them.

| Skill | Encodes |
|---|---|
| `memory-vault` | Key resolution, read/write/archive protocol, the O(1) rule |
| `context-optimization` | Search before read, parallel queries, scope resets |
| `code-search` | Grep/Glob patterns, search sequencing |
| `git-commit` | Conventional commits, subject/body discipline |
| `test-author` | Behaviour over implementation; mocking limits; regression-test order |
| `migration-author` | Immutability, reversible `down`, safe patterns for large tables |
| `perf-regression-hunter` | N+1, unbounded reads, missing indexes, sequential awaits |
| `api-contract-author` | Validation, generated-over-handwritten contracts, versioning |
| `daily-status` | Cross-repo commit digest with noise filters |

---

## Development

```bash
python3 tools/validate_definitions.py --strict   # schema + safety checks
python3 tools/test_validate_definitions.py       # tests for the validator (23 checks)
bash    tools/test_hooks.sh                      # hook behaviour tests (20 checks)
python3 tools/check_links.py                     # internal docs links resolve
bash    scripts/doctor.sh                        # verify an installation
```

CI runs all of the above on every push and pull request, plus a ShellCheck pass and an
end-to-end install into a throwaway workspace.

The hook tests are the ones worth keeping honest. "This script has valid syntax" says
nothing about whether `protect-files.sh` actually returns `2` for an applied migration —
so that is asserted directly, against a real file on disk.

Adding an agent means adding a file, and the validator will reject it if the
permission/tool/turn combination is unsafe.

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — the design decisions and their rationale
- [`docs/WORKFLOW.md`](docs/WORKFLOW.md) — plan → checkpoint → implement → review
- [`docs/MEMORY.md`](docs/MEMORY.md) — the two-layer model and why read cost is O(1)
- [`docs/PERMISSIONS.md`](docs/PERMISSIONS.md) — blast-radius scoping and the safety invariants
- [`docs/ADAPTING.md`](docs/ADAPTING.md) — fitting the kit to your stack

## Provenance

This kit is a clean-room generalisation of a multi-agent system I designed and ran in
production with an engineering team across a four-repository workspace. It contains no
code, conventions or memory from that work — the patterns are re-derived here in a
stack-agnostic form, which is the useful part anyway.

MIT licensed.
