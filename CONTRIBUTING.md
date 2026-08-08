# Contributing

## Adding an agent

1. Copy the closest existing definition from `agents/`.
2. Set **tools to the minimum the job needs**, then permission mode, then turn budget.
3. Write the `description` precisely — it is how the agent gets selected, and a vague one
   means the wrong agent runs.
4. State explicitly what the agent **refuses** to do.
5. `python3 tools/validate_definitions.py`

The validator rejects unsafe combinations — `bypassPermissions` with write tools, or a
write-capable agent over the turn cap. If it rejects yours, the configuration is the
problem.

## Adding a skill

1. `skills/<name>/SKILL.md`, with `name` matching the directory.
2. The `description` decides when the skill loads. Be concrete about the trigger.
3. Reference it from the agents that need it.
4. Encode the **reason**, not just the rule. "Use `.cjs` for migrations" is forgettable;
   "use `.cjs`, because the CLI only loads CommonJS and a `.js` migration is silently never
   picked up" survives contact with a model that would otherwise reason around it.

## Changing a hook

Hooks run with the developer's credentials. Keep them small, dependency-light, and readable
in one sitting.

Choose blocking versus advisory by **reversibility**: block what cannot be undone, warn
about what can. Blocking a reversible mistake creates friction that gets the hook disabled.

## Before opening a pull request

```bash
python3 tools/validate_definitions.py --strict
python3 tools/test_validate_definitions.py
for f in hooks/*.sh scripts/*.sh; do bash -n "$f"; done
bash scripts/doctor.sh
```

## Commit messages

Conventional commits — see `skills/git-commit/SKILL.md`. No AI attribution trailers.
