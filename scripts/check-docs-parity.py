#!/usr/bin/env python3
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
PAIRS = [
    (ROOT / "README.md", ROOT / "README.pt-BR.md"),
    (ROOT / "CONTRIBUTING.md", ROOT / "CONTRIBUTING.pt-BR.md"),
]
for en in sorted((ROOT / "docs").glob("*.md")):
    pt = ROOT / "docs" / "pt-BR" / en.name
    PAIRS.append((en, pt))


def shape(path: Path):
    text = path.read_text(encoding="utf-8")
    headings = [len(m.group(1)) for m in re.finditer(r"^(#{1,6}) ", text, re.M)]
    fences = len(re.findall(r"^```", text, re.M))
    commands = re.findall(r"^(?:claude|codex|python3|bash|git) .*$", text, re.M)
    return headings, fences, commands


def main() -> int:
    errors = []
    for en, pt in PAIRS:
        if not pt.is_file():
            errors.append(f"{pt.relative_to(ROOT)}: par ausente de {en.relative_to(ROOT)}")
            continue
        he, fe, ce = shape(en)
        hp, fp, cp = shape(pt)
        if he != hp:
            errors.append(f"{en.relative_to(ROOT)} x {pt.relative_to(ROOT)}: estrutura de títulos difere {he} x {hp}")
        if fe != fp:
            errors.append(f"{en.relative_to(ROOT)} x {pt.relative_to(ROOT)}: blocos de código {fe} x {fp}")
        if ce != cp:
            errors.append(f"{en.relative_to(ROOT)} x {pt.relative_to(ROOT)}: comandos diferem")
    if errors:
        for e in errors:
            print(f"docs: {e}", file=sys.stderr)
        return 1
    print(f"docs: {len(PAIRS)} pares en/pt-BR com a mesma estrutura")
    return 0


if __name__ == "__main__":
    sys.exit(main())
