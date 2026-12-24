#!/usr/bin/env python3
import json
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
BUNDLE = ROOT / "community" / "dump-this"
SKILL = BUNDLE / "skills" / "dump-this"

ALLOWED_SUFFIX = {".md", ".json", ".png"}
ALLOWED_NAMES = {"LICENSE"}
FORBIDDEN_NAMES = {"AGENTS.md", "CLAUDE.md", ".mcp.json", "marketplace.json", "hooks.json"}
FORBIDDEN_DIRS = {"hooks", "commands", "scripts", ".github", "node_modules"}
MAX_TOTAL = 500 * 1024
MAX_FILE = 256 * 1024
MAX_FILES = 512
FORBIDDEN_MANIFEST_KEYS = {"hooks", "mcpServers", "userConfig", "commands", "experimental"}
COMMAND_PATTERNS = [
    r"python3?\s", r"\bpip3?\s+install", r"\bcurl\s", r"\bwget\s", r"\bnpx\s", r"\bnpm\s+(install|run|exec)",
    r"git\s+clone", r"\bchmod\s", r"\bsudo\s", r"#!/", r"<script", r"\bdumps\s+(publish|remote|install|dest)",
    r"\bbash\s+\S", r"\bsh\s+-c",
]
FENCE = re.compile(r"^\s*```", re.M)
CREDENTIAL_PATTERNS = [
    (r"ghp_[A-Za-z0-9]{20,}", "token do GitHub"),
    (r"sk-[A-Za-z0-9]{20,}", "chave de API"),
    (r"AKIA[0-9A-Z]{16}", "chave da AWS"),
    (r"BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY", "chave privada"),
    (r"(?i)\b(api[_-]?key|secret[_-]?key|client[_-]secret|password)\s*[:=]\s*\S", "credencial atribuída"),
    (r"(?i)bearer\s+[A-Za-z0-9._-]{20,}", "bearer token"),
]
ALLOWED_HOSTS = {
    "https://github.com", "https://grippado.github.io", "https://help.openai.com",
    "https://json-schema.org", "https://support.claude.com", "https://www.designtokens.org",
}
EXEMPT_INVARIANTS = {
    ("skills/dump-this/recipes/publishing.md", "The dumps connector is never part of this resolution"),
    ("skills/dump-this/publishers/dumps-connector.md", "Never use it for internal or company material"),
    ("skills/dump-this/publishers/dumps-enterprise.md", "does not add authentication"),
}
HONEST = [
    (BUNDLE / "README.md", "exist only in the full plugin"),
    (SKILL / "recipes" / "mixxed-feel.md", "exist only in the full"),
    (SKILL / "recipes" / "specialists.md", "exists only in the full plugin"),
]


def squash(text):
    return re.sub(r"\s+", " ", text)


def ref_candidates(text):
    for m in re.finditer(r"\]\(([^)\s]+)\)", text):
        yield m.group(1)
    for m in re.finditer(r"`([A-Za-z0-9_./-]+\.(?:md|json|png))`", text):
        yield m.group(1)


def main():
    errors = []
    if not BUNDLE.is_dir():
        print("community: pasta community/dump-this ausente", file=sys.stderr)
        return 1

    files = [p for p in sorted(BUNDLE.rglob("*")) if p.is_file()]
    total = 0
    for p in files:
        rel = p.relative_to(BUNDLE)
        if p.suffix not in ALLOWED_SUFFIX and p.name not in ALLOWED_NAMES:
            errors.append(f"{rel}: tipo fora da allowlist")
        if p.name in FORBIDDEN_NAMES:
            errors.append(f"{rel}: nome proibido")
        if FORBIDDEN_DIRS & set(rel.parts[:-1]):
            errors.append(f"{rel}: pasta proibida")
        if p.stat().st_mode & 0o111:
            errors.append(f"{rel}: arquivo executável")
        size = p.stat().st_size
        if size > MAX_FILE:
            errors.append(f"{rel}: {size} bytes, acima de {MAX_FILE}")
        if p.suffix != ".png":
            total += size
    if len(files) > MAX_FILES:
        errors.append(f"{len(files)} arquivos, acima de {MAX_FILES}")
    if total > MAX_TOTAL:
        errors.append(f"texto total de {total} bytes, acima de {MAX_TOTAL}")

    root_version = json.loads((ROOT / "plugin.json").read_text(encoding="utf-8"))["version"]
    manifest_path = BUNDLE / ".claude-plugin" / "plugin.json"
    if not manifest_path.is_file():
        errors.append(".claude-plugin/plugin.json ausente")
    else:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        if manifest.get("name") != "dump-this":
            errors.append("manifest: name difere de dump-this")
        if not re.fullmatch(r"\d+\.\d+\.\d+", str(manifest.get("version", ""))):
            errors.append("manifest: version não é SemVer")
        if manifest.get("version") != root_version:
            errors.append(f"manifest: version {manifest.get('version')} difere de {root_version}")
        bad = FORBIDDEN_MANIFEST_KEYS & set(manifest)
        if bad:
            errors.append(f"manifest: chaves proibidas {sorted(bad)}")
        catalog_path = ROOT / "catalog.json"
        if not catalog_path.is_file():
            errors.append("catalog.json ausente")
        else:
            catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
            for key in ("documentationUrl", "supportUrl", "privacyPolicyUrl", "termsOfServiceUrl"):
                value = manifest.get(key)
                if not isinstance(value, str) or not value.startswith("https://"):
                    errors.append(f"manifest: {key} ausente ou sem https")
                elif value != catalog.get(key):
                    errors.append(f"manifest: {key} difere de catalog.json")
        if manifest.get("license") != "MIT" or not (BUNDLE / "LICENSE").is_file():
            errors.append("licença MIT ou arquivo LICENSE ausente")
    skill_md = SKILL / "SKILL.md"
    if skill_md.is_file():
        m = re.search(r'^  version: "([^"]+)"$', skill_md.read_text(encoding="utf-8"), re.M)
        if not m or m.group(1) != root_version:
            errors.append(f"SKILL.md metadata.version difere de {root_version}")
    else:
        errors.append("skills/dump-this/SKILL.md ausente")

    spec = json.loads((ROOT / "tools" / "specialists.json").read_text(encoding="utf-8"))
    ids = {f"dump-recipe-{k}" for k in spec["recipes"]} | {f"dump-style-{k}" for k in spec["styles"]} | set(spec["roles"])
    if len(ids) != 17:
        errors.append(f"tools/specialists.json define {len(ids)} especialistas, esperado 17")
    portable = {p.stem for p in (SKILL / "specialists").glob("*.md")} if (SKILL / "specialists").is_dir() else set()
    native = {p.stem for p in (BUNDLE / "agents").glob("*.md")} if (BUNDLE / "agents").is_dir() else set()
    if portable != ids:
        errors.append(f"especialistas portáteis: faltam {sorted(ids - portable)}, sobram {sorted(portable - ids)}")
    if native != ids:
        errors.append(f"especialistas nativos: faltam {sorted(ids - native)}, sobram {sorted(native - ids)}")

    skill_root = SKILL
    for p in files:
        if p.suffix not in {".md", ".json"}:
            continue
        rel = p.relative_to(BUNDLE)
        text = p.read_text(encoding="utf-8")
        if FENCE.search(text):
            errors.append(f"{rel}: bloco de código")
        for pat in COMMAND_PATTERNS:
            if re.search(pat, text):
                errors.append(f"{rel}: comando ou execução ({pat})")
        for pat, why in CREDENTIAL_PATTERNS:
            if re.search(pat, text):
                errors.append(f"{rel}: {why}")
        for host in re.findall(r"https?://[^/\s\"')]+", text):
            if host not in ALLOWED_HOSTS:
                errors.append(f"{rel}: endereço fora da lista permitida ({host})")
        if p.suffix == ".md":
            for ref in set(ref_candidates(text)):
                if re.match(r"[a-z]+://", ref) or ref.startswith("#") or ref.startswith("mailto:"):
                    continue
                target = ref.split("#")[0]
                if not target:
                    continue
                bases = (p.parent, skill_root, BUNDLE)
                found = any((base / target).resolve().exists() for base in bases)
                if not found and "/" not in target:
                    found = any(q.name == target for q in files)
                if not found:
                    errors.append(f"{rel}: referência sem arquivo ({ref})")

    for path, phrase in HONEST:
        if not path.is_file() or phrase not in squash(path.read_text(encoding="utf-8")):
            errors.append(f"{path.relative_to(BUNDLE)}: falta a frase sobre o que só existe no plugin completo")

    tsv = ROOT / "scripts" / "guardrail-invariants.tsv"
    for line in tsv.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        rel, phrase = line.split("\t", 1)
        if not rel.startswith("skills/dump-this/") or (rel, phrase) in EXEMPT_INVARIANTS:
            continue
        target = BUNDLE / rel
        if not target.is_file() or phrase not in squash(target.read_text(encoding="utf-8")):
            errors.append(f"{rel}: falta a regra '{phrase}'")

    if errors:
        for e in errors:
            print(f"community: {e}", file=sys.stderr)
        return 1
    print(f"community: {len(files)} arquivos, {total} bytes de texto, versão {root_version}, 17 especialistas nos dois formatos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
