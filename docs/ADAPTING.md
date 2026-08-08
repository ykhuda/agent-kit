# Adapting the kit to your stack

The kit ships stack-agnostic. Everything specific to your repositories lives in one config
file, and the definitions describe *how to work* rather than *what your stack is*.

---

## 1. Configure your repositories

```yaml
# agent-kit.config.yml
workspace_root: ""          # empty = auto-resolve

repos:
  - name: backend-api
    lint: "npm run lint:fix"
    typecheck: ""                    # omit or leave empty to skip
    test: "npm test"
    migrations_dir: "db/migrations"

  - name: worker
    lint: "ruff check --fix ."
    typecheck: "mypy ."
    test: "pytest"

protected_paths:
  - "/infra/production/"
```

The hooks read this to decide which toolchain to run for a given file. Repos rarely agree
on tooling; running one global formatter across all of them produces churn and merge
conflicts, so the hook resolves the repo first and uses that repo's own command.

## 2. Write each repo's `CLAUDE.md`

This is the static memory layer, and it does more for output quality than any prompt
tuning. Keep it lean and factual:

- Stack and versions
- Directory layout and what belongs where
- The request/data flow through the system
- Naming and file conventions
- How to run tests, lint, migrations
- Integration points and external dependencies
- Anything surprising — the thing every new engineer gets wrong

Do **not** put task state here. That is the evolving layer.

## 3. Adjust the agents

The shipped agents assume a broadly conventional layering (route → validation → handler →
logic → data). If yours differs, edit `agents/backend/api-developer.md` — the workflow
section — to match. Everything else generalises.

Add agents for roles you actually have: a data-pipeline agent, an infrastructure agent, a
mobile agent. Copy the closest existing file, keep the frontmatter schema, and run the
validator.

## 4. Adjust the skills

`migration-author`, `test-author` and `api-contract-author` describe principles rather than
a specific framework, but they are worth a pass to add your specifics — your migration file
convention, your test framework's idioms, your contract format.

Delete what does not apply. A skill that describes a tool you do not use is noise competing
for attention with the ones that matter.

## 5. Wire the hooks

Add the block from [`../hooks/README.md`](../hooks/README.md) to the `.claude/settings.json`
where you start sessions. Verify the event and matcher shape against your runtime's current
documentation — hook schemas change between versions.

Extend `protected_paths` with anything in your workspace an agent must never edit:
production infrastructure, generated clients, vendored code.

## 6. Verify

```bash
bash scripts/doctor.sh
python3 tools/validate_definitions.py --strict
```

---

## Using a different agent runtime

The concepts port; the mechanics may not.

| Concept | What to check |
|---|---|
| Agent definitions | Does your runtime load Markdown + frontmatter? If not, translate the frontmatter to its config format — the body is just a prompt. |
| Permission modes | Names differ. The invariant that matters is *read-only agents may have elevated permission; write-capable agents may not*. |
| Turn budgets | If unsupported, bound cost another way — a token budget, or a wall-clock timeout. |
| Hooks | If there is no tool-event hook system, move enforcement to pre-commit hooks and CI. Weaker, because it catches the write after the fact, but far better than instruction alone. |
| Skills | If unsupported, inline the relevant skill content into the agents that need it. |

The four ideas — checkpoint before implementation, two-layer memory with constant read
cost, permission scoped to blast radius, and instruction paired with enforcement — are not
runtime-specific. The file formats are.
