# Hooks

Deterministic automation on tool events. These are the part of the system that does not
depend on the model behaving well.

| Hook | Event | Behaviour |
|------|-------|-----------|
| `protect-files.sh` | PreToolUse (Edit/Write) | **Blocks** edits to secrets, lockfiles, VCS internals, build output, generated artefacts and **existing** migrations. Creating a new migration is allowed. Exit 2 = blocked. |
| `format-on-edit.sh` | PostToolUse (Edit/Write) | Runs the **target repo's own** lint/format command from `agent-kit.config.yml`. Advisory. |
| `typecheck-on-edit.sh` | PostToolUse (Edit/Write) | Runs the **target repo's own** typecheck command, if it declares one. Advisory. |

## Blocking versus advisory

The split is by **reversibility**, not by importance.

Editing an applied migration silently diverges environments and may be unrecoverable — that
blocks. A type error mid-implementation is expected and trivially fixable, and blocking on
it would stop legitimate work — that warns.

Not everything that can be automated should be able to stop you.

## Wiring

Add this to the `.claude/settings.json` where you start sessions — the workspace root
and/or each repo:

```jsonc
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Edit|Write|MultiEdit",
        "hooks": [ { "type": "command", "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/protect-files.sh" } ] }
    ],
    "PostToolUse": [
      { "matcher": "Edit|Write|MultiEdit",
        "hooks": [
          { "type": "command", "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/format-on-edit.sh" },
          { "type": "command", "command": "$CLAUDE_PROJECT_DIR/.claude/hooks/typecheck-on-edit.sh" }
        ] }
    ]
  }
}
```

`settings.json` is per-repo and gitignored, so each developer adds this once. Verify the
event and matcher shape against your agent runtime's current documentation — hook schemas
change between versions.

## Security

Hooks run as shell commands **with your credentials**. Review every script before enabling
one — that applies to these as much as to any you find elsewhere.

These three read the edited file path, resolve which repo it belongs to, and either block
the write or run that repo's own lint/typecheck command. They make no network calls and
touch nothing outside the edited file's repository.
