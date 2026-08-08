---
name: git-commit
description: |
  Write conventional commit messages — type, scope, imperative subject and an explanatory
  body. Use when committing, when preparing a commit message for review, or when splitting
  a mixed change set into coherent commits.
---

# Git Commit

Format:

```
<type>(<scope>): <subject>

<body>

<footer>
```

The type is the **first token**. Tooling parses it — release automation, changelog
generation and commit linting all key off that position.

## Types

| Type | Use |
|---|---|
| `feat` | A new capability |
| `fix` | A bug fix |
| `perf` | A change made for performance |
| `refactor` | Behaviour-preserving restructuring |
| `docs` | Documentation only |
| `test` | Tests only |
| `build` | Build system, dependencies |
| `ci` | Pipeline configuration |
| `chore` | Maintenance with no src/test change |
| `style` | Formatting only, no code change |
| `revert` | Reverts a previous commit |

## Subject

- Imperative mood: "add", not "added" or "adds". It completes *"this commit will …"*.
- Lowercase, no trailing period, 50 characters or fewer.
- Say what changed, not which files changed.

```
GOOD  feat(orders): add cancellation endpoint
GOOD  fix(auth): reject expired refresh tokens
BAD   fix: bug fix                     (says nothing)
BAD   feat(orders): Added new endpoint for cancelling orders.   (tense, case, period, length)
```

## Body

Wrap at 72 characters. Explain **why**, and what the alternative was — the diff already
shows what changed. If the change is self-evident, omit the body.

```
fix(orders): reject cancellation after fulfilment

Cancelling a fulfilled order left the payment captured and the stock
decremented, so refunds had to be issued manually. Guard at the state
transition rather than in the handler, so every caller is covered.
```

## Footer

Breaking changes and issue links:

```
BREAKING CHANGE: `GET /orders` now paginates by default; pass `?limit=0` for all.

Refs: ABC-123
```

## Rules

- **One logical change per commit.** If the subject needs "and", split it.
- Never commit generated artifacts, lockfile-only noise, or secrets.
- Never add AI attribution or co-author trailers.
- If the staged diff spans unrelated concerns, propose the split instead of one vague message.
