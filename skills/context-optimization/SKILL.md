---
name: context-optimization
description: |
  Minimise context-window usage when working in large codebases — targeted reads instead of
  whole files, parallel search before loading, and deliberate scope resets between tasks.
  Apply automatically when reading several files, starting a large task, or switching
  between unrelated pieces of work.
---

# Context Optimization

Context is a budget, not a bucket. Everything you load competes with everything else for
the model's attention — an over-full context does not just cost more, it reasons worse.

---

## 1. Search before you read

Finding the line is cheap. Loading the file is expensive.

```
BAD                                    GOOD
Read: services/order.js  (600 lines)   Grep: pattern="function cancelOrder"
Read: services/payment.js (500 lines)  → then Read that region with offset+limit
```

Reach for `Read` on a whole file only when the file is genuinely small, or when you need
its overall structure rather than one part of it.

## 2. Parallelise independent queries

Independent tool calls belong in a **single message**. Five parallel queries complete in
roughly the time of one; five sequential ones cost five round-trips.

Sequential is only correct when query N+1 genuinely depends on the result of query N.

## 3. Query specifically

```
BAD:  pattern="user"        path=<entire workspace>
GOOD: pattern="resolveUserPermissions"  glob="*.js"  path=<one service dir>
```

A broad pattern returns hundreds of matches you then have to read to discard. Narrow the
path and the glob before you narrow the regex.

## 4. Read the map before the territory

Before exploring a repo, read its `CLAUDE.md` (or README). Ten lines describing where
things live will save fifty file reads locating them.

## 5. Reset between tasks

When switching to unrelated work, state what is now irrelevant rather than carrying it.
Stale context is worse than absent context: it invites confidently wrong connections
between two things that have nothing to do with each other.

## 6. Summarise as you go

When you finish exploring an area, write down the conclusion — the pattern, the file, the
gotcha. Then you can stop carrying the raw material you derived it from.

## Budget guide

| Situation | Approach |
|---|---|
| Locating a symbol | Grep only — do not read |
| Understanding one function | Grep, then read that region |
| Following a data flow | Grep each hop, read only where it branches |
| Learning a convention | Read one or two neighbouring files fully |
| Whole-file read | Only when small, or when structure itself is the question |
