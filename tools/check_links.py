#!/usr/bin/env python3
"""
Check that relative links in Markdown files resolve to something on disk.

External links (http, https, mailto) and pure anchors are skipped — this only
verifies the internal wiring, which is the part that silently rots when a file
is renamed.

Exit 0 if everything resolves, 1 otherwise.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

LINK = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
SKIP_PREFIXES = ("http://", "https://", "mailto:", "#", "tel:")
SKIP_DIRS = {".git", "node_modules", "__pycache__", ".venv"}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--root", default=".", help="directory to scan (default: cwd)")
    args = ap.parse_args()

    root = Path(args.root).resolve()
    broken: list[str] = []
    checked = 0

    for md in sorted(root.rglob("*.md")):
        if any(part in SKIP_DIRS for part in md.parts):
            continue
        try:
            text = md.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as exc:
            print(f"warning: could not read {md}: {exc}", file=sys.stderr)
            continue

        for m in LINK.finditer(text):
            target = m.group(1).strip()
            if target.startswith(SKIP_PREFIXES) or not target:
                continue
            checked += 1
            path = (md.parent / target.split("#")[0]).resolve()
            if not path.exists():
                broken.append(f"{md.relative_to(root)} -> {target}")

    for b in broken:
        print(f"error:   broken link: {b}", file=sys.stderr)

    status = "FAIL" if broken else "OK"
    print(f"{status}  {checked} internal link(s) checked · {len(broken)} broken")
    return 1 if broken else 0


if __name__ == "__main__":
    raise SystemExit(main())
