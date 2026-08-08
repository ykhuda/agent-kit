#!/usr/bin/env python3
"""
Validate agent and skill definitions against the agent-kit schema.

Definitions are Markdown files with YAML frontmatter. They are prompts, which
means nothing fails at "compile time" — a typo in `permissionMode` or a missing
`maxTurns` does not raise an error, it silently changes how much damage an agent
can do. This validator is the type system for that.

Checks performed
----------------
Agents (agents/**/*.md)
  * frontmatter present and parseable
  * required keys: name, description, model, permissionMode, tools, maxTurns
  * `name` matches the filename (so `@name` resolves to the file you expect)
  * `model` in the allowed set
  * `permissionMode` in the allowed set
  * `tools` is a non-empty list of known tool names
  * `maxTurns` is a positive int within a sane bound
  * declared `skills` all exist on disk
  * SAFETY: an agent granted `bypassPermissions` may not hold write tools
  * SAFETY: an agent holding write tools must declare a turn budget <= WRITE_TURN_CAP

Skills (skills/*/SKILL.md)
  * frontmatter present, with `name` and `description`
  * `name` matches its directory
  * description is long enough to actually drive skill selection

Exit code 0 if everything passes, 1 otherwise. Designed to run in CI.
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

# --- schema -----------------------------------------------------------------

ALLOWED_MODELS = {"haiku", "sonnet", "opus", "inherit"}
ALLOWED_PERMISSION_MODES = {"default", "acceptEdits", "bypassPermissions", "plan"}

READ_TOOLS = {"Read", "Glob", "Grep", "WebFetch", "WebSearch", "Bash"}
WRITE_TOOLS = {"Write", "Edit", "MultiEdit", "NotebookEdit"}
ALLOWED_TOOLS = READ_TOOLS | WRITE_TOOLS

REQUIRED_AGENT_KEYS = ("name", "description", "model", "permissionMode", "tools", "maxTurns")
REQUIRED_SKILL_KEYS = ("name", "description")

# An agent that can write files should not also be allowed to run for a very
# long time unattended — that combination is how a bad plan becomes a bad diff
# across fifty files.
WRITE_TURN_CAP = 40
MAX_TURN_CAP = 100
MIN_SKILL_DESCRIPTION = 40


# --- tiny YAML frontmatter reader -------------------------------------------
# Deliberately dependency-free: this runs in CI on a bare runner. It supports
# exactly the subset the schema uses — scalars, block lists, and block scalars.

class FrontmatterError(ValueError):
    pass


def split_frontmatter(text: str) -> str:
    if not text.startswith("---"):
        raise FrontmatterError("file does not start with '---' frontmatter")
    lines = text.splitlines()
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            return "\n".join(lines[1:i])
    raise FrontmatterError("frontmatter opened with '---' but never closed")


def parse_frontmatter(block: str) -> dict[str, Any]:
    data: dict[str, Any] = {}
    key: str | None = None
    mode: str | None = None  # 'list' | 'block'
    buf: list[str] = []

    def flush() -> None:
        nonlocal key, mode, buf
        if key is None:
            return
        if mode == "list":
            data[key] = list(buf)
        elif mode == "block":
            data[key] = " ".join(s.strip() for s in buf if s.strip())
        key, mode, buf = None, None, []

    for raw in block.splitlines():
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue

        if mode == "list" and re.match(r"^\s+-\s+", raw):
            buf.append(raw.split("-", 1)[1].strip())
            continue
        if mode == "block" and raw.startswith((" ", "\t")):
            buf.append(raw)
            continue

        m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*):\s*(.*)$", raw)
        if not m:
            continue
        flush()
        k, v = m.group(1), m.group(2).strip()
        if v in ("|", ">", "|-", ">-"):
            key, mode, buf = k, "block", []
        elif v == "":
            key, mode, buf = k, "list", []
        else:
            data[k] = _scalar(v)
    flush()
    return data


def _scalar(v: str) -> Any:
    if len(v) >= 2 and v[0] == v[-1] and v[0] in "\"'":
        return v[1:-1]
    if re.fullmatch(r"-?\d+", v):
        return int(v)
    low = v.lower()
    if low in ("true", "false"):
        return low == "true"
    return v


# --- results ----------------------------------------------------------------

@dataclass
class Report:
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    checked: int = 0

    def error(self, where: Path, msg: str) -> None:
        self.errors.append(f"{where}: {msg}")

    def warn(self, where: Path, msg: str) -> None:
        self.warnings.append(f"{where}: {msg}")


# --- validation -------------------------------------------------------------

def validate_agent(path: Path, known_skills: set[str], rep: Report) -> None:
    rep.checked += 1
    try:
        fm = parse_frontmatter(split_frontmatter(path.read_text(encoding="utf-8")))
    except FrontmatterError as exc:
        rep.error(path, str(exc))
        return

    for k in REQUIRED_AGENT_KEYS:
        if k not in fm:
            rep.error(path, f"missing required key '{k}'")

    name = fm.get("name")
    if name and name != path.stem:
        rep.error(path, f"name '{name}' does not match filename '{path.stem}'")

    model = fm.get("model")
    if model and model not in ALLOWED_MODELS:
        rep.error(path, f"model '{model}' not in {sorted(ALLOWED_MODELS)}")

    mode = fm.get("permissionMode")
    if mode and mode not in ALLOWED_PERMISSION_MODES:
        rep.error(path, f"permissionMode '{mode}' not in {sorted(ALLOWED_PERMISSION_MODES)}")

    tools = fm.get("tools")
    if tools is not None:
        if not isinstance(tools, list) or not tools:
            rep.error(path, "tools must be a non-empty list")
            tools = []
        else:
            for t in tools:
                if t not in ALLOWED_TOOLS:
                    rep.error(path, f"unknown tool '{t}'")
    else:
        tools = []

    turns = fm.get("maxTurns")
    if turns is not None:
        if not isinstance(turns, int) or turns <= 0:
            rep.error(path, f"maxTurns must be a positive integer, got {turns!r}")
        elif turns > MAX_TURN_CAP:
            rep.error(path, f"maxTurns {turns} exceeds cap {MAX_TURN_CAP}")

    for s in fm.get("skills", []) or []:
        if s not in known_skills:
            rep.error(path, f"declares unknown skill '{s}'")

    # --- safety invariants ---
    writes = set(tools) & WRITE_TOOLS

    if mode == "bypassPermissions" and writes:
        rep.error(
            path,
            "SAFETY: permissionMode 'bypassPermissions' combined with write tools "
            f"{sorted(writes)}. Elevated permission is only acceptable for read-only agents.",
        )

    if writes and isinstance(turns, int) and turns > WRITE_TURN_CAP:
        rep.error(
            path,
            f"SAFETY: write-capable agent with maxTurns {turns} exceeds "
            f"write cap {WRITE_TURN_CAP}.",
        )

    desc = fm.get("description", "")
    if isinstance(desc, str) and len(desc) < 60:
        rep.warn(path, "description is short — agents are selected by description; be specific")


def validate_skill(path: Path, rep: Report) -> None:
    rep.checked += 1
    try:
        fm = parse_frontmatter(split_frontmatter(path.read_text(encoding="utf-8")))
    except FrontmatterError as exc:
        rep.error(path, str(exc))
        return

    for k in REQUIRED_SKILL_KEYS:
        if k not in fm:
            rep.error(path, f"missing required key '{k}'")

    name = fm.get("name")
    expected = path.parent.name
    if name and name != expected:
        rep.error(path, f"name '{name}' does not match directory '{expected}'")

    desc = fm.get("description", "")
    if isinstance(desc, str) and 0 < len(desc) < MIN_SKILL_DESCRIPTION:
        rep.warn(path, "description is short — this is what decides when the skill loads")


def run(root: Path) -> Report:
    rep = Report()
    skills_dir = root / "skills"
    agents_dir = root / "agents"

    known_skills = {p.parent.name for p in sorted(skills_dir.glob("*/SKILL.md"))}

    for p in sorted(skills_dir.glob("*/SKILL.md")):
        validate_skill(p, rep)

    for d in sorted(skills_dir.iterdir()) if skills_dir.exists() else []:
        if d.is_dir() and not (d / "SKILL.md").exists():
            rep.error(d, "skill directory has no SKILL.md")

    for p in sorted(agents_dir.rglob("*.md")):
        validate_agent(p, known_skills, rep)

    return rep


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[1])
    ap.add_argument("--root", default=str(Path(__file__).resolve().parent.parent),
                    help="agent-kit root (defaults to the repo containing this script)")
    ap.add_argument("--strict", action="store_true", help="treat warnings as errors")
    args = ap.parse_args()

    root = Path(args.root)
    if not (root / "agents").exists():
        print(f"error: no agents/ directory under {root}", file=sys.stderr)
        return 2

    rep = run(root)

    for w in rep.warnings:
        print(f"warning: {w}")
    for e in rep.errors:
        print(f"error:   {e}", file=sys.stderr)

    failed = bool(rep.errors) or (args.strict and bool(rep.warnings))
    status = "FAIL" if failed else "OK"
    print(
        f"\n{status}  {rep.checked} definitions checked · "
        f"{len(rep.errors)} error(s) · {len(rep.warnings)} warning(s)"
    )
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
