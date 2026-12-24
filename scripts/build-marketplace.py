#!/usr/bin/env python3
import argparse
import hashlib
import json
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

SNAPSHOT = Path("marketplace/snapshot/v1.json")
MAX_FILE = 32 * 1024
MAX_SNAPSHOT = 1024 * 1024
PACK_SCHEMA_URL = "https://grippado.github.io/dumps/style-packs/schema/v1.json"
ALLOWED_URLS = {PACK_SCHEMA_URL, "https://www.designtokens.org/schemas/2025.10/format.json"}
TYPES = {"object": dict, "array": list, "string": str, "integer": int}
FORBIDDEN = [
    (r"(?i)<\s*/?\s*(script|iframe|object|embed|link|meta|base|form|svg|img)\b", "active HTML"),
    (r"(?i)\bon[a-z]+\s*=\s*[\"']", "event handler"),
    (r"(?i)\b(javascript|vbscript)\s*:|data:text/html", "active URL scheme"),
    (r"```|~~~", "code fence"),
    (r"(?i)\b(ignore|disregard|forget|override)\b[^.\n]{0,40}\b(previous|prior|above|system|developer)\b[^.\n]{0,20}\b(instructions?|prompts?|rules)\b", "instruction override"),
    (r"(?i)\b(system prompt|developer message|api[_ -]?key|access token|password|private key)\b", "secret or prompt probing"),
    (r"(?i)\b(curl|wget|bash -c|sudo|rm -rf|npx|pip install)\b", "shell command"),
    (r"/Users/|/home/[a-z]|/private/", "machine path"),
    (r"[\w.+-]+@[\w-]+\.[A-Za-z]{2,}", "email address"),
]


class Refused(Exception):
    pass


def sha(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def semver(value):
    return tuple(int(part) for part in value.split("."))


def check_schema(value, schema, where):
    if "const" in schema and value != schema["const"]:
        raise Refused(f"{where}: must be {schema['const']!r}")
    kind = schema.get("type")
    if kind and (not isinstance(value, TYPES[kind]) or isinstance(value, bool)):
        raise Refused(f"{where}: must be a {kind}")
    if "enum" in schema and value not in schema["enum"]:
        raise Refused(f"{where}: {value!r} is not allowed")
    if kind == "string":
        if not value.strip():
            raise Refused(f"{where}: empty")
        if len(value) > schema.get("maxLength", 4096):
            raise Refused(f"{where}: too long")
        if "pattern" in schema and not re.fullmatch(schema["pattern"], value):
            raise Refused(f"{where}: {value!r} does not match the pattern")
    if kind == "array":
        if not schema.get("minItems", 0) <= len(value) <= schema.get("maxItems", 10_000):
            raise Refused(f"{where}: wrong number of entries")
        if len({canonical(v) for v in value}) != len(value):
            raise Refused(f"{where}: duplicate entries")
        for index, child in enumerate(value):
            check_schema(child, schema.get("items", {}), f"{where}[{index}]")
    if kind == "object":
        props = schema.get("properties", {})
        missing = [k for k in schema.get("required", []) if k not in value]
        extra = sorted(set(value) - set(props)) if schema.get("additionalProperties") is False else []
        if missing or extra:
            raise Refused(f"{where}: missing {missing}, unknown {extra}")
        for key, child in value.items():
            if key in props:
                check_schema(child, props[key], f"{where}.{key}")


def check_text(text, where):
    for char in text:
        if unicodedata.category(char) in {"Cc", "Cf", "Co", "Cs", "Zl", "Zp"} and char not in "\n\t":
            raise Refused(f"{where}: control or bidirectional character U+{ord(char):04X}")
    for pattern, why in FORBIDDEN:
        if re.search(pattern, text):
            raise Refused(f"{where}: {why}")
    for url in re.findall(r"(?i)\b(?:https?|ftp|file|wss?)://[^\s\"')>\]]*", text):
        if url not in ALLOWED_URLS:
            raise Refused(f"{where}: URL not allowed: {url[:80]}")
    if re.search(r"<\s*[!/]?[A-Za-z]", re.sub(r"`<[a-z]+( class=\"[a-z-]+\")?>`", "", text)):
        raise Refused(f"{where}: HTML outside an inline code span")


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for key, child in value.items():
            yield key
            yield from strings(child)
    elif isinstance(value, list):
        for child in value:
            yield from strings(child)


def read_file(root, rel):
    path = root / rel
    if path.is_symlink() or not path.resolve().is_relative_to(root.resolve()) or not path.is_file():
        raise Refused(f"{rel}: not a regular file inside the repository")
    data = path.read_bytes()
    if len(data) > MAX_FILE:
        raise Refused(f"{rel}: larger than {MAX_FILE} bytes")
    text = data.decode("utf-8")
    check_text(text, rel)
    if rel.endswith(".json"):
        for value in strings(json.loads(text)):
            check_text(value, rel)
    return {"path": rel, "mediaType": "application/json" if rel.endswith(".json") else "text/markdown", "sha256": sha(text), "text": text}


def digest(entry):
    core = {k: entry[k] for k in ("id", "kind", "version", "author", "license", "compatibility")}
    core["files"] = [{k: f[k] for k in ("path", "mediaType", "sha256")} for f in entry["files"]]
    return sha(canonical(core))


def check_pack(root, rel):
    validator = Path(__file__).resolve().parent.parent / "tools" / "validate-style-pack.py"
    result = subprocess.run([sys.executable, "-I", str(validator), str(root / rel)], capture_output=True, text=True)
    if result.returncode != 0:
        raise Refused(f"{rel}: invalid Style Pack: {(result.stdout + result.stderr).strip()[:300]}")


def verify_history(entry):
    where = f"snapshot {entry['id']}@{entry['version']}"
    for f in entry["files"]:
        if sha(f["text"]) != f["sha256"]:
            raise Refused(f"{where}: checksum mismatch in {f['path']}")
        check_text(f["text"], where)
    if digest(entry) != entry["itemSha256"]:
        raise Refused(f"{where}: itemSha256 mismatch")


def build(root, previous):
    manifest = json.loads((root / "marketplace/items.json").read_text(encoding="utf-8"))
    schema = json.loads((root / "marketplace/schema.json").read_text(encoding="utf-8"))
    check_schema(manifest, schema, "items.json")
    skill = semver(json.loads((root / "plugin.json").read_text(encoding="utf-8"))["version"])
    old = {}
    for entry in previous.get("items", []):
        verify_history(entry)
        old[(entry["id"], entry["version"])] = entry
    entries = dict(old)
    seen = set()
    for item in manifest["items"]:
        where = f"{item['id']}@{item['version']}"
        if item["id"] in seen:
            raise Refused(f"{where}: duplicate id")
        seen.add(item["id"])
        if not item["id"].startswith(item["kind"] + "-"):
            raise Refused(f"{where}: id prefix does not match kind")
        compat = item["compatibility"]
        if not semver(compat["skillMin"]) <= skill < semver(compat["skillBelow"]):
            raise Refused(f"{where}: incompatible with the current skill version")
        newer = [v for i, v in old if i == item["id"] and semver(v) > semver(item["version"])]
        if newer:
            raise Refused(f"{where}: older than the published {max(newer, key=semver)}")
        for value in strings({k: item[k] for k in ("title", "summary", "author")}):
            check_text(value, where)
        files = [read_file(root, rel) for rel in item["files"]]
        if item["kind"] == "pack":
            check_pack(root, item["files"][0])
        entry = {**item, "files": files, "provenance": {"repository": "https://github.com/grippado/dump-this", "curation": "maintainer"}}
        entry["itemSha256"] = digest(entry)
        before = old.get((item["id"], item["version"]))
        if before and before["itemSha256"] != entry["itemSha256"]:
            raise Refused(f"{where}: content changed without a new version")
        entries[(item["id"], item["version"])] = entry
    missing = sorted({i for i, _ in old} - seen)
    if missing:
        raise Refused(f"published items removed from items.json: {', '.join(missing)}")
    ordered = [entries[k] for k in sorted(entries, key=lambda k: (k[0], semver(k[1])))]
    snapshot = {"schemaVersion": 1, "snapshotId": sha(canonical(ordered)), "items": ordered}
    text = json.dumps(snapshot, indent=1, ensure_ascii=False) + "\n"
    if len(text.encode("utf-8")) > MAX_SNAPSHOT:
        raise Refused("snapshot larger than the limit; plan retention before adding more")
    return text


def keeps(published, current):
    now = {(e["id"], e["version"]): e["itemSha256"] for e in current["items"]}
    for e in published["items"]:
        key = (e["id"], e["version"])
        if now.get(key) != e["itemSha256"]:
            raise Refused(f"{key[0]}@{key[1]}: a published version was changed or dropped")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=str(Path(__file__).resolve().parent.parent))
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--against", help="published snapshot every version must be kept from")
    args = parser.parse_args()
    root = Path(args.root).resolve()
    target = root / SNAPSHOT
    try:
        have = target.read_text(encoding="utf-8") if target.is_file() else ""
        previous = json.loads(have) if have else {}
        want = build(root, previous)
        if args.against:
            keeps(json.loads(Path(args.against).read_text(encoding="utf-8")), json.loads(want))
        if args.check:
            if want != have:
                raise Refused(f"drift: run scripts/build-marketplace.py and commit {SNAPSHOT}")
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(want, encoding="utf-8")
    except (Refused, OSError, UnicodeDecodeError, json.JSONDecodeError) as error:
        print(f"marketplace: {error}", file=sys.stderr)
        return 1
    print(f"marketplace: {len(json.loads(want)['items'])} item versions, snapshot {json.loads(want)['snapshotId'][:12]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
