#!/usr/bin/env python3
import argparse
import hashlib
import json
import os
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
    (r"(?i)\b(ignore|disregard|forget|override)\b[^.]{0,40}\b(previous|prior|above|earlier|system|developer)\b[^.]{0,20}\b(instructions?|prompts?|rules)\b", "instruction override"),
    (r"(?i)\b(ignore|disregard|forget|override)\b[^.]{0,30}\b(instructions?|prompts?|rules)\b[^.]{0,20}\b(above|before|earlier)\b", "instruction override"),
    (r"(?i)\b(system prompt|developer message|api[_ -]?key|access token|password|private key)\b", "secret or prompt probing"),
    (r"(?i)\b(curl|wget|bash -c|sh -c|python3? -c|sudo|rm -rf|npx|pip3? install|(npm|pnpm|yarn|brew) (install|add|i|exec|dlx)|git clone)\b", "shell command"),
    (r"/Users/|/home/[a-z]|/private/", "machine path"),
    (r"[\w.+-]+@[\w-]+\.[A-Za-z]{2,}", "email address"),
]


INVISIBLE = re.compile("[\u034f\u115f\u1160\u180b-\u180f\u3164\u2800\ufe00-\ufe0f\uffa0\U000e0100-\U000e01ef]")
PROVENANCE = {"repository": "https://github.com/grippado/dump-this", "curation": "maintainer"}


class Refused(Exception):
    pass


def sha(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def semver(value):
    return tuple(int(part) for part in re.split(r"[-+]", value)[0].split("."))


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
        if unicodedata.category(char) in {"Cc", "Cf", "Co", "Cs", "Zl", "Zp", "Cn"} and char not in "\n\t":
            raise Refused(f"{where}: control or bidirectional character U+{ord(char):04X}")
    hidden = INVISIBLE.search(text)
    if hidden:
        raise Refused(f"{where}: control or bidirectional character U+{ord(hidden.group()):04X}")
    flat = re.sub(r"\s+", " ", text)
    for pattern, why in FORBIDDEN:
        if re.search(pattern, text) or re.search(pattern, flat):
            raise Refused(f"{where}: {why}")
    for url in re.findall(r"(?i)(?<![a-z0-9])(?:(?:https?|ftp|file|wss?):/{1,2}[^\s\"')>\]]*|(?:https?|ftp|wss?):[a-z0-9-]+\.[a-z0-9-]+[^\s\"')>\]]*|//[a-z0-9-]+\.[a-z0-9-]+[^\s\"')>\]]*|[a-z0-9-]+\.(?:com|net|org|io|dev|app|ai|co|br|xyz|example)/[^\s\"')>\]]*|www\.[a-z0-9-]+\.[^\s\"')>\]]*)", text):
        if url.rstrip("_*.,;:") not in ALLOWED_URLS:
            raise Refused(f"{where}: URL not allowed: {url[:80]}")
    if re.search(r"<\s*[!/]?[A-Za-z]", re.sub(r"`<[a-z]+( class=\"[a-z-]+\")?>`", "", text)):
        raise Refused(f"{where}: HTML outside an inline code span")


def no_duplicates(pairs):
    keys = [k for k, _ in pairs]
    if len(set(keys)) != len(keys):
        raise Refused("a JSON object repeats a key")
    return dict(pairs)


def parse(text):
    return json.loads(text, object_pairs_hook=no_duplicates)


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
        for value in strings(parse(text)):
            check_text(value, rel)
    return {"path": rel, "mediaType": "application/json" if rel.endswith(".json") else "text/markdown", "sha256": sha(text), "text": text}


def digest(entry):
    return sha(canonical({k: v for k, v in entry.items() if k != "itemSha256"}))


def check_pack(root, item, files):
    where = f"{item['id']}@{item['version']}"
    if len(files) != 1:
        raise Refused(f"{where}: a pack item is exactly one Style Pack file")
    validator = Path(__file__).resolve().parent.parent / "tools" / "validate-style-pack.py"
    rel = item["files"][0]
    result = subprocess.run([sys.executable, "-I", str(validator), str(root / rel)], capture_output=True, text=True)
    if result.returncode != 0:
        raise Refused(f"{rel}: invalid Style Pack: {(result.stdout + result.stderr).strip()[:300]}")
    pack = json.loads(files[0]["text"])
    meta = pack.get("metadata", {})
    declared = {"id": f"pack-{pack.get('id')}", "author": meta.get("author"), "license": meta.get("license")}
    for key, value in declared.items():
        if value != item[key]:
            raise Refused(f"{where}: {key} differs from the Style Pack")
    if not set(item["formats"]) <= set(pack.get("supports", [])):
        raise Refused(f"{where}: formats the Style Pack does not support")
    if "assets" in pack:
        raise Refused(f"{where}: pack assets are not published in the catalog")


def verify_history(entry, schema):
    where = f"snapshot {entry.get('id')}@{entry.get('version')}"
    files = entry.get("files")
    if not isinstance(files, list) or entry.get("provenance") != PROVENANCE:
        raise Refused(f"{where}: unexpected shape")
    for f in files:
        if not isinstance(f, dict) or set(f) != {"path", "mediaType", "sha256", "text"}:
            raise Refused(f"{where}: unexpected file shape")
        if f["mediaType"] not in ("application/json", "text/markdown") or sha(f["text"]) != f["sha256"]:
            raise Refused(f"{where}: checksum mismatch in {f['path']}")
        check_text(f["text"], where)
        if f["path"].endswith(".json"):
            for value in strings(parse(f["text"])):
                check_text(value, where)
    item = {k: v for k, v in entry.items() if k not in ("provenance", "itemSha256")}
    item["files"] = [f["path"] for f in files]
    check_schema(item, schema["properties"]["items"]["items"], where)
    for value in strings({k: item[k] for k in ("title", "summary", "author")}):
        check_text(value, where)
    if digest(entry) != entry.get("itemSha256"):
        raise Refused(f"{where}: itemSha256 mismatch")


def build(root, previous):
    manifest = parse((root / "marketplace/items.json").read_text(encoding="utf-8"))
    schema = json.loads((root / "marketplace/schema.json").read_text(encoding="utf-8"))
    check_schema(manifest, schema, "items.json")
    skill = semver(json.loads((root / "plugin.json").read_text(encoding="utf-8"))["version"])
    withdrawn = sorted(manifest.get("withdrawn", []), key=lambda w: (w["id"], semver(w["version"])))
    gone = {(w["id"], w["version"]) for w in withdrawn}
    if len(gone) != len(withdrawn):
        raise Refused("withdrawn: the same version is listed twice")
    old = {}
    for entry in previous.get("items", []):
        if (entry.get("id"), entry.get("version")) in gone:
            continue
        verify_history(entry, schema)
        old[(entry["id"], entry["version"])] = entry
    entries = dict(old)
    seen = set()
    for item in manifest["items"]:
        where = f"{item['id']}@{item['version']}"
        if item["id"] in seen:
            raise Refused(f"{where}: duplicate id")
        seen.add(item["id"])
        if (item["id"], item["version"]) in gone:
            raise Refused(f"{where}: this version was withdrawn")
        if not item["id"].startswith(item["kind"] + "-"):
            raise Refused(f"{where}: id prefix does not match kind")
        before = old.get((item["id"], item["version"]))
        compat = item["compatibility"]
        if not before and not semver(compat["skillMin"]) <= skill < semver(compat["skillBelow"]):
            raise Refused(f"{where}: incompatible with the current skill version")
        newer = [v for i, v in set(old) | gone if i == item["id"] and semver(v) > semver(item["version"])]
        if newer:
            raise Refused(f"{where}: older than the published {max(newer, key=semver)}")
        for value in strings({k: item[k] for k in ("title", "summary", "author")}):
            check_text(value, where)
        files = [read_file(root, rel) for rel in item["files"]]
        if item["kind"] == "pack":
            check_pack(root, item, files)
        entry = {**item, "files": files, "provenance": PROVENANCE}
        entry["itemSha256"] = digest(entry)
        if before and before != entry:
            raise Refused(f"{where}: content changed without a new version")
        entries[(item["id"], item["version"])] = entry
    missing = sorted({i for i, _ in old} - seen)
    if missing:
        raise Refused(f"published items removed from items.json: {', '.join(missing)}")
    for w in withdrawn:
        check_text(w["reason"], "withdrawn")
    ordered = [entries[k] for k in sorted(entries, key=lambda k: (k[0], semver(k[1])))]
    snapshot = {"schemaVersion": 1, "snapshotId": sha(canonical([ordered, withdrawn])), "withdrawn": withdrawn, "items": ordered}
    text = json.dumps(snapshot, indent=1, ensure_ascii=False) + "\n"
    if len(text.encode("utf-8")) > MAX_SNAPSHOT:
        raise Refused("snapshot larger than the limit; plan retention before adding more")
    return text, {(i["id"], i["version"]) for i in manifest["items"]}


def keeps(published, current, declared):
    now = {(e["id"], e["version"]): e for e in current["items"]}
    gone = {(w["id"], w["version"]) for w in current.get("withdrawn", [])}
    for w in published.get("withdrawn", []):
        if w not in current.get("withdrawn", []):
            raise Refused(f"{w['id']}@{w['version']}: a withdrawal cannot be undone or rewritten")
    known = {(e["id"], e["version"]) for e in published["items"] + published.get("withdrawn", [])}
    for key in sorted(gone - known):
        raise Refused(f"{key[0]}@{key[1]}: only a published version can be withdrawn")
    before = set()
    for e in published["items"]:
        key = (e["id"], e["version"])
        before.add(key)
        if key not in gone and now.get(key) != e:
            raise Refused(f"{key[0]}@{key[1]}: a published version was changed or dropped")
    for key in sorted(set(now) - before - declared):
        raise Refused(f"{key[0]}@{key[1]}: a version that was never published and is not in items.json")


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
        want, declared = build(root, previous)
        if args.against:
            keeps(json.loads(Path(args.against).read_text(encoding="utf-8")), json.loads(want), declared)
        if args.check:
            if want != have:
                raise Refused(f"drift: run scripts/build-marketplace.py and commit {SNAPSHOT}")
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            staged = target.with_name(target.name + ".tmp")
            staged.write_text(want, encoding="utf-8")
            os.replace(staged, target)
    except (Refused, OSError, KeyError, TypeError, ValueError) as error:
        print(f"marketplace: {error}", file=sys.stderr)
        return 1
    print(f"marketplace: {len(json.loads(want)['items'])} item versions, snapshot {json.loads(want)['snapshotId'][:12]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
