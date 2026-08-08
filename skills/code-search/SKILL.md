---
name: code-search
description: |
  Find symbols, patterns, routes, models and usages quickly across every repository in the
  workspace using Grep and Glob. Use when you need all occurrences of something, or when
  locating where a concept is implemented before reading any file.
---

# Code Search

Fast, precise search across the workspace. Paths are relative to `$WORKSPACE_ROOT` — the
folder containing your repositories as siblings.

```bash
# Resolve it once per session
if [ -z "${WORKSPACE_ROOT:-}" ]; then
  TOP="$(git rev-parse --show-toplevel 2>/dev/null)"
  if [ -n "$TOP" ]; then WORKSPACE_ROOT="$(dirname "$TOP")"; else WORKSPACE_ROOT="$PWD"; fi
fi
```

---

## Tool choice

| Question | Tool |
|---|---|
| "Where is this symbol used?" | Grep, `output_mode=content` |
| "Which files mention this?" | Grep, `output_mode=files_with_matches` |
| "Is there a file named like this?" | Glob |
| "How many places do this?" | Grep, `output_mode=count` |

## Patterns worth knowing

```
# Route definitions (Express-style)
pattern="(router|app)\.(get|post|put|patch|delete)\(" glob="*.{js,ts}"

# Function or method definition, not its call sites
pattern="(async )?function name\(|name\s*[:=]\s*(async )?\(" 

# Imports of a module — find the blast radius before you change it
pattern="from ['\"].*module-name|require\(['\"].*module-name"

# TODO/FIXME with attribution
pattern="(TODO|FIXME|HACK)\(?[A-Za-z]*\)?:"

# Environment variables actually read by the code
pattern="process\.env\.[A-Z_]+|os\.environ(\.get)?\[?['\"][A-Z_]+"
```

## Sequencing a search

1. **Narrow the path first.** One repo, then one directory. Most wasted search time is
   scanning code that could not possibly contain the answer.
2. **Filter by glob** before you complicate the regex.
3. **`files_with_matches` first**, `content` second. Learn the shape of the result set
   before you pull the lines.
4. **Escape literal braces and brackets** — this is ripgrep, not shell glob.

## Rules

- Never search vendored or generated output: `node_modules`, `dist`, `build`, `.git`,
  `vendor`, `__pycache__`, lockfiles.
- A search that returns 200 matches has failed — narrow it rather than reading the results.
- If a symbol appears in only one place, that is worth noticing: it may be dead code.
