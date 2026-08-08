#!/usr/bin/env python3
"""
Tests for the definition validator.

Run: python3 tools/test_validate_definitions.py
(no pytest required — this has to run on a bare CI runner)

The safety invariants are the reason this file exists. A validator that only
checks "is the YAML well formed" would pass an agent that has bypassPermissions
and Write, which is precisely the configuration that turns a bad plan into a
bad diff. Those two cases are asserted explicitly below.
"""

from __future__ import annotations

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from validate_definitions import (  # noqa: E402
    FrontmatterError,
    Report,
    parse_frontmatter,
    run,
    split_frontmatter,
    validate_agent,
)

FAILURES: list[str] = []


def check(name: str, cond: bool, detail: str = "") -> None:
    if cond:
        print(f"  pass  {name}")
    else:
        print(f"  FAIL  {name} {detail}")
        FAILURES.append(name)


AGENT = """---
name: {name}
description: {desc}
model: {model}
permissionMode: {mode}
tools:
{tools}
maxTurns: {turns}
{skills}---

## Role
Body text.
"""


def make_agent(tmp: Path, name="probe", desc="A sufficiently long description of when to use this agent in practice.",
               model="sonnet", mode="default", tools=("Read", "Grep"), turns=20, skills=()) -> Path:
    tool_block = "\n".join(f"  - {t}" for t in tools)
    skill_block = ""
    if skills:
        skill_block = "skills:\n" + "\n".join(f"  - {s}" for s in skills) + "\n"
    p = tmp / f"{name}.md"
    p.write_text(AGENT.format(name=name, desc=desc, model=model, mode=mode,
                              tools=tool_block, turns=turns, skills=skill_block))
    return p


def errors_for(path: Path, skills: set[str] | None = None) -> list[str]:
    rep = Report()
    validate_agent(path, skills or set(), rep)
    return rep.errors


def main() -> int:
    print("frontmatter parsing")
    check("splits frontmatter", split_frontmatter("---\na: 1\n---\nbody").strip() == "a: 1")
    try:
        split_frontmatter("no frontmatter")
        check("rejects missing frontmatter", False)
    except FrontmatterError:
        check("rejects missing frontmatter", True)
    try:
        split_frontmatter("---\na: 1\nnever closed")
        check("rejects unterminated frontmatter", False)
    except FrontmatterError:
        check("rejects unterminated frontmatter", True)

    fm = parse_frontmatter("name: x\nmaxTurns: 12\ntools:\n  - Read\n  - Edit\nflag: true")
    check("parses scalars", fm["name"] == "x")
    check("parses ints", fm["maxTurns"] == 12 and isinstance(fm["maxTurns"], int))
    check("parses lists", fm["tools"] == ["Read", "Edit"])
    check("parses bools", fm["flag"] is True)
    fm2 = parse_frontmatter("description: |\n  line one\n  line two\nmodel: haiku")
    check("parses block scalars", "line one line two" in fm2["description"])
    check("resumes keys after block", fm2["model"] == "haiku")

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)

        print("\nschema checks")
        check("valid agent passes", errors_for(make_agent(tmp)) == [])
        check("rejects unknown model",
              any("model" in e for e in errors_for(make_agent(tmp, name="m", model="gpt9"))))
        check("rejects unknown permissionMode",
              any("permissionMode" in e for e in errors_for(make_agent(tmp, name="pm", mode="yolo"))))
        check("rejects unknown tool",
              any("unknown tool" in e for e in errors_for(make_agent(tmp, name="t", tools=("Read", "Telepathy")))))
        check("rejects zero maxTurns",
              any("maxTurns" in e for e in errors_for(make_agent(tmp, name="z", turns=0))))
        check("rejects maxTurns over global cap",
              any("cap" in e for e in errors_for(make_agent(tmp, name="big", turns=500))))
        check("rejects unknown skill",
              any("unknown skill" in e for e in errors_for(make_agent(tmp, name="s", skills=("ghost",)))))
        check("accepts known skill",
              errors_for(make_agent(tmp, name="s2", skills=("real",)), skills={"real"}) == [])

        nm = tmp / "renamed.md"
        nm.write_text(make_agent(tmp, name="original").read_text())
        check("rejects name/filename mismatch", any("does not match filename" in e for e in errors_for(nm)))

        print("\nsafety invariants")
        errs = errors_for(make_agent(tmp, name="danger", mode="bypassPermissions",
                                     tools=("Read", "Write")))
        check("blocks bypassPermissions + write tools", any("SAFETY" in e for e in errs), errs)

        ok = errors_for(make_agent(tmp, name="gatherer", mode="bypassPermissions",
                                   tools=("Read", "Grep", "Glob")))
        check("allows bypassPermissions when read-only", ok == [], ok)

        errs = errors_for(make_agent(tmp, name="marathon", mode="acceptEdits",
                                     tools=("Read", "Edit"), turns=90))
        check("blocks write agent over turn cap", any("SAFETY" in e for e in errs), errs)

        ok = errors_for(make_agent(tmp, name="worker", mode="acceptEdits",
                                   tools=("Read", "Edit"), turns=30))
        check("allows write agent within turn cap", ok == [], ok)

    print("\nrepository self-check")
    root = Path(__file__).resolve().parent.parent
    rep = run(root)
    check("shipped definitions validate", not rep.errors,
          "\n         " + "\n         ".join(rep.errors))
    check("shipped definitions are non-empty", rep.checked > 0, f"checked={rep.checked}")

    print()
    if FAILURES:
        print(f"FAIL — {len(FAILURES)} failing check(s): {', '.join(FAILURES)}")
        return 1
    print("OK — all checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
