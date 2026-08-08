# Walkthrough

One task, end to end, with what lands in memory at each step.

**Task:** let a customer cancel an order that has not yet shipped.
**Repos:** `backend-api`, `web-frontend`.

---

## 1. Plan

```
@planner plan ABC-123 (customer order cancellation)
Scope: backend-api + web-frontend
```

The planner resolves the key, reads `memory/INDEX.md` (no existing folder), delegates
context gathering, and writes:

**`memory/ABC-123-order-cancellation/plan.md`**

```markdown
# ABC-123 — Plan

**Status:** planned
**Repos:** backend-api, web-frontend

## Goal
A customer can cancel their own order while it is still cancellable. Cancelling
releases reserved stock and refunds any captured payment.

## Acceptance criteria
- [ ] AC1 — POST /orders/:id/cancel returns 200 for a cancellable order the caller owns
- [ ] AC2 — returns 409 when the order has already shipped
- [ ] AC3 — returns 404 when the order belongs to another user (not 403 — no existence leak)
- [ ] AC4 — reserved stock is released and captured payment refunded, atomically
- [ ] AC5 — the order detail page shows a Cancel action only when the order is cancellable

## Phases
### Phase 1 — cancellation domain rule + state transition   (backend-api, @api-developer)
- Delivers: a single guarded transition usable by any caller
- Files: services/order-state.js, models/order.js
- Conventions: guard at the transition, not in the handler, so every caller is covered

### Phase 2 — endpoint, validation, tests   (backend-api, @api-developer)
- Delivers: POST /orders/:id/cancel with auth, validation, transaction
- Files: routes/orders.js, validators/order.js, handlers/orders.js
- Conventions: mirror the existing refund endpoint

### Phase 3 — client state + action   (web-frontend, @state-manager then @ui-component)
- Delivers: cancel thunk, cache invalidation, conditional Cancel button
- Files: store/orders/*, components/OrderDetail/*

## Risks / open questions
- Partial-fulfilment orders: is cancellation all-or-nothing? Assuming yes — needs confirmation.
- Refund is an external call inside a state transition. Must not hold the DB transaction
  open across it; use the existing outbox pattern.

## Context references
- `backend-api/handlers/orders-refund.js` — closest existing pattern
- `backend-api/services/order-state.js` — where transitions live
```

Then it **stops**:

> Three phases. Two open questions before implementation — partial fulfilment, and
> confirmation that the outbox pattern is the right home for the refund call. Approve or
> adjust?

**This is the moment that pays for the whole workflow.** The open question about the refund
call inside a transaction is the kind of thing that becomes a lock-wait incident three weeks
after shipping. Cost to fix here: one sentence.

---

## 2. Checkpoint

You answer: partial fulfilment is out of scope for this ticket; yes, use the outbox.

The planner updates the plan, syncs memory, and hands over.

---

## 3. Implement Phase 1

```
@api-developer implement Phase 1 of ABC-123
```

The agent reads the plan, reads the neighbouring state-transition code, mirrors it, and
implements the guard. It appends:

**`memory/ABC-123-order-cancellation/progress.md`**

```markdown
## 2026-08-08 — Phase 1

**Done:** `canCancel(order)` predicate + guarded `cancel` transition in services/order-state.js
**Decisions:** guard at the transition rather than the handler, so the admin path is covered too
**Deviations from plan:** none
**Remaining:** nothing in this phase
**Blockers:** none
```

Note what it did **not** do: it stopped at the phase boundary rather than continuing into
the endpoint.

---

## 4. Review Phase 1

```
@reviewer review Phase 1 of ABC-123
```

Runs lint → typecheck → tests → performance scan, then assesses alignment:

**`memory/ABC-123-order-cancellation/report.md`**

```markdown
## 2026-08-08 — Phase 1

| Gate | Result | Notes |
|------|--------|-------|
| Lint / format | pass | |
| Typecheck | n/a | JS repo |
| Tests | pass | 6 passed |
| Performance scan | clean | |

**Plan alignment:** matches
**Acceptance criteria:** AC2 satisfied; AC1/3/4/5 pending later phases
**Conventions:** consistent with services/order-state.js

**Findings**
- services/order-state.js:88 — `canCancel` does not consider partially fulfilled orders.
  Out of scope per the checkpoint, but it will return true for them. Worth an explicit
  TODO so the next reader does not assume it was considered.

**Verdict:** proceed
```

The finding is not a test failure. No gate caught it — it came from comparing the code to
the plan and the plan to the conversation. That comparison is why the reviewer is a separate
agent rather than a test command.

---

## 5. Repeat, then finish

Phases 2 and 3 follow the same loop. At the end:

```
@commit-message
```

Then archive: final outcome, a `## Lessons` block, and **promotion** —

> The outbox-for-external-calls-inside-transactions rule applies to every future endpoint in
> this repo, not just this ticket. Promote it to `backend-api/CLAUDE.md`.

`git mv memory/ABC-123-order-cancellation memory/archive/`, update the index, sync.

The next task in that repo starts with that rule already loaded, and nobody had to remember
to tell it.
