---
name: migration-author
description: |
  Write database migration files following the target repository's conventions — schema
  changes, indexes, constraints and safe backfills. NEVER executes migrations; authoring
  only. Use when a task requires a column, table, index, constraint or enum change.
---

# Migration Author

Migrations are the most dangerous routine change in a codebase: they are stateful, they run
against real data, and several of them cannot be undone. Everything here exists because of
that.

## Hard rules

1. **Never run the migration.** Do not execute the migrate command, or anything that
   triggers it. Write the file and hand it back. Automated runs against the wrong
   environment are an entire category of avoidable incident, and the cost of the human
   typing the command themselves is seconds.

2. **Never edit an applied migration.** Once a migration has run anywhere, it is immutable —
   editing it means environments silently diverge. Add a new migration instead. The
   pre-tool hook blocks this, but do not rely on the hook to remember the rule.

3. **Always provide a reversible `down`.** If an operation genuinely cannot be reversed —
   dropping a column that holds real data — say so explicitly and ask for confirmation
   before writing it.

4. **Match the repo's file convention exactly**: naming, timestamp format, module style and
   directory. Read two or three recent migrations first. A migration that does not match
   the expected pattern may silently never be picked up by the runner.

## Workflow

1. Read 2–3 recent migrations from the repo's migrations directory.
2. Check the current model or schema definition to confirm column names and types, and to
   avoid adding something that already exists.
3. Write the migration.
4. Report the path and what it does. Remind the human it is **not applied** until they run it.

## Safe patterns for large tables

- **Adding a NOT NULL column**: add it nullable, backfill in batches, then add the
  constraint. Adding it non-null with a default rewrites the table and takes a lock.
- **Adding an index**: use the concurrent/online variant if the database supports it.
- **Renaming**: prefer add → dual-write → backfill → drop over an in-place rename, which
  breaks any deployed code still using the old name.
- **Dropping**: separate the code change from the drop, and ship the drop only after the
  code that used it is fully rolled out.
- **Backfills**: batch them, make them resumable, and keep them out of the migration itself
  if the table is large — a migration that runs for an hour blocks deploys.

## Output

Path to the created file and a one-line summary. Call out explicitly if anything in it is
irreversible or takes a lock.
