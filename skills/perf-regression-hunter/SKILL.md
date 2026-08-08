---
name: perf-regression-hunter
description: |
  Scan a diff for database and performance regressions before commit or review — N+1
  queries, unbounded result sets, missing indexes, sequential awaits on independent work,
  and over-fetching. Read-only; reports findings and never edits code.
---

# Performance Regression Hunter

Most production performance problems are not exotic. They are the same five mistakes,
introduced in a diff that looked fine in review because the data set was small in
development. This skill looks for exactly those.

Read-only by design: it produces a report, it does not change code. Whether a finding is
worth fixing is a judgement call that belongs to a human.

## What to look for

1. **N+1 queries.** A query issued inside a loop, `map`, or per-item helper. Look for a
   query call whose argument is a loop variable. Fix by batching with an `IN` clause or by
   eager-loading the relation.

2. **Unbounded result sets.** A "fetch all" with no filter, limit or pagination — especially
   on tables that grow without bound: orders, events, users, logs, sessions. Fine at 1,000
   rows, fatal at 10 million.

3. **Missing index behind a new predicate.** If the diff adds a `WHERE` or `ORDER BY` on a
   column, check the migration history for an index on it. No index means a sequential scan
   that gets slower every week.

4. **Sequential awaits on independent work.** Two awaited calls in a row where the second
   does not consume the first: the latency is the sum instead of the maximum. Fix by
   gathering them concurrently.

5. **Over-fetching.** Selecting every column when three are used, or loading a relation that
   is never read. Matters most on wide tables and in loops.

6. **Nested transactions and lock scope.** A transaction that wraps a network call, or a
   function that opens its own transaction while already inside one — a reliable route to
   lock-wait timeouts under concurrency.

## Workflow

1. Get the diff against the integration branch, restricted to source files. Exclude tests,
   lockfiles and migrations — they have different characteristics and generate false
   positives here.
2. Read each changed region and check it against the list above.
3. When a new predicate appears, grep the migrations directory for a matching index before
   reporting it as missing.
4. Report.

## Output

```
## Performance review — N findings

### High — likely regression
- path/to/file.js:42 — N+1: query inside `orders.map()`. Batch with `IN`.

### Medium — worth checking
- path/to/file.js:88 — fetch-all on a large table with no limit.

### Low — style
- path/to/file.js:120 — two independent awaits could run concurrently.

### Clean
Reviewed with no findings: a.js, b.js
```

State findings with the file and line. If there are none, say so plainly — a review that
always finds something trains people to ignore it.
