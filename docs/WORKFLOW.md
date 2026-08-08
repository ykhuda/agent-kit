# Workflow

How a task moves from idea to merged code.

```
1. @planner        → memory/<key>/plan.md   (phases + acceptance criteria)   [planned]
2. ⏸ CHECKPOINT     → a human confirms or adjusts the plan
3. domain agent    → implements phase N     → appends progress.md       [in-progress]
4. @reviewer       → gates + alignment      → report.md               [phase-N-done]
5. repeat 3–4 per phase
6. @commit-message → archive via memory-vault                                 [done]
```

Step 2 is the quality lever. Everything else is machinery around it.

---

## Scaling to task size

| Size | Path |
|---|---|
| **Trivial** — one obvious edit | Skip planner and reviewer. Go straight to a domain agent. Optionally log one line in `progress.md`. |
| **Standard** — a feature in 2–4 phases | Full cycle. |
| **Complex / high-risk** — migrations, money, auth, cross-repo, anything irreversible | Full cycle, with deeper analysis and a **specific** risks section. Consider more, smaller phases. |

The planner assesses this first and is explicitly instructed not to manufacture phases for
small work. A process heavier than the work it governs gets abandoned.

## Choosing the implementing agent

| Work | Agent |
|---|---|
| Backend endpoint or business logic | `@api-developer` |
| Component, styling, accessibility | `@ui-component` |
| Store, selectors, API wiring | `@state-manager` |
| Bug with a reproduction | `@debugger` |
| Cross-repo context before planning | `@context-gatherer` |
| Vague request that needs shaping | `@prompt-author` |
| Commit message | `@commit-message` |

## Phase boundaries

A phase is the unit of review. It should be:

- **Independently reviewable** — one `@reviewer` pass covers it
- **Coherent** — one concern, not "everything in the backend"
- **Verifiable** — it moves at least one acceptance criterion

An implementing agent stops at the phase boundary. Running past it means the review has more
surface than it can meaningfully cover, which is how review becomes rubber-stamping.

## When the plan turns out to be wrong

It will, sometimes. The implementing agent is instructed to **stop and say so** rather than
quietly implementing something else.

Go back to `@planner` with what was learned. Update `plan.md`, note the change in
`progress.md`, and continue. A plan that silently diverges from the implementation is worse
than no plan, because the review then checks against a document nobody is following.

## Keys and memory

Tasks are keyed board-agnostically: ticket key → git branch → `adhoc/<date>-<slug>`. Work is
never blocked by not having a ticket, and the vault is not coupled to one issue tracker.

Memory syncs after every write, to the kit's default branch, independently of the code PR.
See [`MEMORY.md`](MEMORY.md).
