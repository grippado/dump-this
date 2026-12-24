#!/usr/bin/env python3
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
INVARIANTS = ROOT / "scripts" / "guardrail-invariants.tsv"

CORE = [ROOT / "skills" / "dump-this", ROOT / "chatgpt", ROOT / "commands"]
ADAPTER_ZONE = {
    ROOT / "skills" / "dump-this" / "recipes" / "publishing.md",
}
ADAPTER_DIR = ROOT / "skills" / "dump-this" / "publishers"

FORBIDDEN_EVERYWHERE = [
    (r"violeet", "tooling pessoal no conteúdo da skill"),
    (r"gripp\.link", "host pessoal no conteúdo da skill"),
    (r"googletagmanager|gtag\(|G-[A-Z0-9]{8,}", "analytics no conteúdo da skill"),
    (r"/Users/|/home/[a-z]", "caminho de máquina"),
    (r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}", "e-mail"),
]
CHATGPT_LIMIT = 8000
FROZEN_SCHEMA_URL = "https://grippado.github.io/dumps/style-packs/schema/v1.json"
FORBIDDEN_OUTSIDE_ADAPTERS = [
    (r"(?i)dumps", "menção a dumps fora de publishers/ e do índice de publishing.md"),
    (r"DUMPS_GA_ID", "analytics no conteúdo da skill"),
]


def squash(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def files():
    for base in CORE:
        if base.is_file():
            yield base
        else:
            for p in sorted(base.rglob("*")):
                if p.is_file() and p.suffix in {".md", ".txt", ".json"}:
                    yield p


def main() -> int:
    errors = []

    for line in INVARIANTS.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        rel, phrase = line.split("\t", 1)
        target = ROOT / rel
        if not target.is_file():
            errors.append(f"invariante sem arquivo: {rel}")
            continue
        if phrase not in squash(target.read_text(encoding="utf-8")):
            errors.append(f"{rel}: falta a regra '{phrase}'")

    for p in files():
        text = p.read_text(encoding="utf-8")
        rel = p.relative_to(ROOT)
        for pattern, why in FORBIDDEN_EVERYWHERE:
            if re.search(pattern, text):
                errors.append(f"{rel}: {why} ({pattern})")
        in_adapter = ADAPTER_DIR in p.parents
        if not in_adapter and p not in ADAPTER_ZONE:
            scrubbed = text.replace(FROZEN_SCHEMA_URL, "")
            for pattern, why in FORBIDDEN_OUTSIDE_ADAPTERS:
                if re.search(pattern, scrubbed):
                    errors.append(f"{rel}: {why}")

    size = len((ROOT / "chatgpt" / "instructions.md").read_text(encoding="utf-8"))
    if size > CHATGPT_LIMIT:
        errors.append(f"chatgpt/instructions.md tem {size} caracteres, acima do limite de {CHATGPT_LIMIT}")

    if errors:
        for e in errors:
            print(f"guardrails: {e}", file=sys.stderr)
        return 1
    print("guardrails: invariantes presentes, núcleo neutro")
    return 0


if __name__ == "__main__":
    sys.exit(main())
