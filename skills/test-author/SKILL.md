---
name: test-author
description: |
  Write unit and integration tests that match the target repository's existing framework,
  structure and fixture patterns. Use when adding tests for new code, covering a bug with a
  regression test, or extending an existing suite.
---

# Test Author

Match the repo. A test that is technically correct but stylistically foreign is friction
for every reviewer who reads it afterwards.

## Workflow

1. **Read one or two existing tests** covering similar logic. Mirror their imports,
   structure, fixture approach and naming. This is the fastest way to get everything right
   at once.
2. **Read the code under test** — its exports, dependencies, and the behaviour actually
   worth asserting.
3. Write the test where the repo puts tests, named the way the repo names them.
4. Run it. A test you have not executed is a guess.

## What to test

- The contract: given this input, this output.
- Boundaries: empty, one, many, maximum.
- Error paths: what should fail, and how.
- The specific regression, when fixing a bug.

## What not to test

- Framework or library behaviour — that is their test suite's job.
- Private internals. Test through the public surface, or the tests break on every refactor
  that changes nothing observable.
- Trivial getters, constants, or pass-through wrappers.

## Rules

- **Test observable behaviour, not implementation.** Prefer asserting inputs and outputs
  over asserting which internal function was called. Mock-call assertions lock in the
  current structure and break on refactors that changed no behaviour.
- **Be careful what you mock.** Mocking the database makes tests fast and makes them lie —
  divergence between the mock and the real schema is a well-known source of green suites
  and broken production. If a test needs the real thing, use the real thing; if it must be
  a pure unit test, mock the narrowest possible seam.
- **Keep tests independent.** Fresh fixtures per test, no shared mutable state, no reliance
  on execution order.
- **Avoid snapshots** unless explicitly asked. They rot silently: a wrong snapshot gets
  regenerated and committed, and the regression ships green.
- **A regression test must fail before the fix.** Verify that it does, then apply the fix.
  Otherwise you have written a test that proves nothing.

## Output

Report the file path, one line per assertion describing what it covers, and whether the
test was actually run.
