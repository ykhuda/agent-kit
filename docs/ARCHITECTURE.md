# Architecture

The rationale behind each design decision. If you only read one document here, read this
one — the rest is detail.

---

## The premise

An agent is a probabilistic actor with real credentials operating on real systems. Every
design decision in this kit follows from taking both halves of that sentence seriously.

Treating it as merely probabilistic gives you an impressive demo that nobody trusts with
production. Treating it as merely a tool with credentials gives you automation that cannot
adapt. The useful posture is: **give it room to reason, and put hard boundaries around the
consequences.**

---

## 1. Reasoning and execution are separated

The planner reasons. The domain agents execute. The reviewer verifies. No agent does two of
those.

This is the same boundary that makes LLM systems shippable in production generally: let the
model produce a **validated plan**, then let deterministic machinery act on it. Reasoning is
probabilistic and that is fine — as long as what it emits is checked before anything acts on
it.

The practical benefit is attribution. When output is wrong, it is wrong in exactly one
place: the plan was wrong, the implementation diverged from the plan, or the review missed
something. Each has a different fix. A single agent that plans-and-implements gives you a
bad diff and no way to tell which part of its reasoning failed.

## 2. The checkpoint is placed where leverage is highest

Human attention is the scarcest resource in the loop, so it should be spent where it changes
the most.

Reviewing a diff is judging work already paid for. Sunk cost is real: a reviewer looking at
400 lines that work will approve an approach they would have rejected as a proposal.
Reviewing a plan costs minutes and redirects everything downstream.

So the planner **stops**. Not "asks permission to continue" — stops, having written the plan
to memory, and waits.

The corollary is that the workflow must scale down or people will route around it. Trivial
work skips planning entirely; the planner is explicitly instructed not to manufacture
phases. A process that costs more than the work it governs gets abandoned, and then you have
no process.

## 3. Capability is scoped to blast radius

Uniform capability is the mistake. If every agent gets the same tools and runs to the same
limit, then the cheapest task carries the same risk as the most dangerous one.

Three dimensions, set per agent:

- **Tools.** Read-only agents get read tools. This is not a hint — it is the difference
  between an agent that can be given broad permission safely and one that cannot.
- **Permission mode.** `bypassPermissions` is acceptable *only* for read-only agents. The
  validator enforces this pairing.
- **Turn budget.** `maxTurns` bounds both runaway cost and runaway damage. Loop termination
  becomes a property of the configuration rather than a hope about model behaviour.

`@context-gatherer` illustrates the trade cleanly: maximum read permission, zero write
capability. It can look anywhere, and the worst outcome of a confused run is a wasted
minute.

## 4. Instruction is always paired with enforcement

A prompt is a probability distribution over behaviours, not a constraint. Under pressure —
a long session, an ambiguous task, a plan that turned out to be wrong — the distribution
shifts.

So every rule that actually matters exists twice: once as instruction, so the agent
understands *why*; once as enforcement, so being convinced otherwise does not help.

The rule for choosing whether enforcement blocks or warns is **reversibility**:

| | Blocks | Warns |
|---|---|---|
| Editing an applied migration | ✅ | |
| Writing to `.env` or a lockfile | ✅ | |
| A type error mid-implementation | | ✅ |
| A formatting deviation | | ✅ |

Blocking a reversible mistake creates friction that trains people to disable the hook.
Warning about an irreversible one is not a safeguard.

## 5. Memory has two layers with different lifecycles

Conflating "how the code works" with "what we're doing this week" is why project-memory
systems decay.

**Static** — conventions, structure, integration points. Changes rarely. Loaded every
session. Belongs in each repo's `CLAUDE.md`, kept lean.

**Evolving** — the current task's plan, progress and review. Changes constantly. Read
selectively, archived when done.

They have opposite access patterns, so they get opposite storage. The static layer is small
and always loaded; the evolving layer is large and almost never loaded in full.

### The O(1) read policy

An agent reads the index plus **one** task folder. Never siblings, never the archive.

This is the load-bearing decision of the memory design. The obvious implementation — load
relevant history — degrades continuously: more history means more context, more cost, worse
focus, until the memory system is a net negative and people stop writing to it. Constant
read cost means the vault can grow for years without the system getting slower.

Archiving is what keeps the active set small, and the archive being excluded by default is
what makes archiving safe.

### Promotion closes the loop

At archive time, a task records its lessons; anything that is a durable convention moves
into the repo's `CLAUDE.md`.

Without this, memory only accumulates. With it, finishing a task measurably improves the
static layer that every future session loads. Episodic memory feeding semantic memory is
the difference between a log and a system that learns.

### Memory commits separately from code

Notes go to the kit's default branch immediately, not onto a feature branch. Three
consequences, all of them the point:

- Notes survive their branch being squashed, rebased or abandoned.
- A teammate picks up your reasoning before your code merges.
- Memory is never gated on code review, which is a completely unrelated process.

The two are linked by storing the PR URL in the index row. That is sufficient.

## 6. Definitions are typed, because prompts are not

An agent definition is Markdown. Nothing fails at compile time. A typo in `permissionMode`
does not raise an error — it silently changes what the agent is allowed to do.

`tools/validate_definitions.py` is the type system for that surface. Beyond schema checks,
it enforces the two invariants that actually prevent incidents:

- an agent with `bypassPermissions` **may not** hold write tools
- an agent with write tools **may not** exceed the write turn cap

Both fail CI. They encode the reasoning in §3 as a build-time property rather than a
convention someone has to remember while reviewing a new agent at 6pm.

---

## What this kit deliberately does not do

- **No runtime.** It configures an existing agent runtime rather than replacing one.
- **No model-driven tool selection at runtime.** The task graph is fixed and the model plans
  within it. Autonomous tool choice introduces recovery problems — loop termination, cost
  bounding, wrong-tool recovery — that this kit does not attempt to solve. What it provides
  is the substrate those would need underneath them: bounded turns, scoped permission,
  durable state, deterministic enforcement.
- **No stack opinions.** Every repo-specific command lives in `agent-kit.config.yml`.
  Definitions describe *how to work*, never *what your stack is*.
