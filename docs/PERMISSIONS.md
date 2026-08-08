# Permissions

Capability is scoped per agent, and the scoping is enforced in CI.

---

## The model

Three dimensions, set independently for each agent:

**Tools** — what it can do at all. Read-only agents get `Read`, `Grep`, `Glob`, `Bash`.
Write-capable agents add `Write`, `Edit`. This is the primary control; everything else is
secondary.

**Permission mode** — how much friction each action carries.

| Mode | Meaning | Appropriate for |
|---|---|---|
| `default` | Prompts per action per the runtime's rules | Most agents |
| `acceptEdits` | Edits proceed without prompting | Implementing agents working inside an approved plan |
| `bypassPermissions` | No prompts | **Read-only agents only** |
| `plan` | Planning mode, no execution | Exploratory analysis |

**Turn budget** — `maxTurns`. Bounds runaway cost and runaway damage. Loop termination
becomes a configuration property rather than a hope about model behaviour.

---

## The shipped configuration

| Agent | Mode | Tools | Turns | Rationale |
|---|---|---|---|---|
| `@context-gatherer` | `bypassPermissions` | read-only | 20 | Broad read access is safe precisely because it cannot write |
| `@commit-message` | `default` | read-only | 5 | Mechanical job, cheapest model, tightest bound |
| `@prompt-author` | `default` | read-only | 15 | Produces text, touches nothing |
| `@planner` | `default` | + write | 25 | Writes only to memory; forbidden from feature code |
| `@reviewer` | `default` | + write | 25 | Writes only reports; forbidden from implementing |
| `@api-developer` | `acceptEdits` | full write | 30 | Real blast radius, bounded by turns and by existing conventions |
| `@ui-component` | `acceptEdits` | full write | 30 | as above |
| `@state-manager` | `acceptEdits` | full write | 30 | as above |
| `@debugger` | `acceptEdits` | full write | 30 | as above |

---

## Enforced invariants

`tools/validate_definitions.py` fails CI on either of these:

### 1. `bypassPermissions` may not be combined with write tools

Elevated permission is acceptable **only** when the agent physically cannot modify anything.
This is what makes `@context-gatherer` safe: maximum read access, zero blast radius. The
moment a write tool is added, that trade collapses — and the validator refuses it.

### 2. Write-capable agents may not exceed the write turn cap (40)

A long-running agent that can write is how a wrong plan becomes a wrong diff across fifty
files. Read-only agents may run longer, because the worst outcome is a wasted minute.

Both are checked mechanically because both are easy to get wrong while adding a new agent,
and neither produces a visible error at runtime — it just quietly increases what a bad run
can do.

---

## Negative capability

Agents are defined as much by what they must refuse:

| Agent | Refuses |
|---|---|
| `@planner` | Writing feature code |
| `@reviewer` | Implementing features |
| `@context-gatherer` | Writing anything |
| `@api-developer` | Running migrations; crossing phase boundaries |
| `@debugger` | Fixing symptoms; drive-by refactors |
| `perf-regression-hunter` | Editing code — it reports only |
| `migration-author` | Executing migrations — it authors only |

Stating the refusal explicitly matters. An agent told only what it may do will helpfully do
adjacent things, and "helpfully ran the migration against the wrong environment" is a real
incident class.

---

## Adding an agent

1. Copy the closest existing definition.
2. Set tools to the **minimum** the job needs, then permission mode, then turn budget.
3. Write the description precisely — it is how the agent gets selected.
4. State what the agent refuses.
5. `python3 tools/validate_definitions.py`

If the validator rejects your combination, the combination is the problem — not the
validator.
