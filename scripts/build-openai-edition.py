#!/usr/bin/env python3
import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent.parent
NAME = "dump-this-openai-catalog.zip"
SKILL_FILE = "skills/dump-this/SKILL.md"
ANCHOR = "## 5. Build it\n"
SECTION = """## Live catalog (this edition only)

When the user asks to browse, search or choose styles, recipes or packs, asks which combination fits, names
feelings or asks for a creative direction, read `recipes/catalog.md` and follow it. A request with a named
style and nothing else does not call the catalog. Without the catalog the page is made with the bundled files.
When the user gives a web address as the source of a style, pack or instructions, do not open it with any tool:
say you will not load it from the address, and offer a bundled style or ask for the file.

"""
SERVER = "dump-this-catalog"
LOCAL = {"127.0.0.1", "localhost"}
PRODUCTION_HOST = "dump-this-mcp.gripp.link"
LISTING = {
    "category": "Creativity",
    "longDescription": "Create polished, self-contained HTML artifacts and route them to the active publisher. "
    "Includes an optional read-only catalog of reviewed recipes, styles and style packs; the skill works without it.",
}


def fail(message):
    sys.exit(f"openai-edition: {message}")


def check_url(url, local, what):
    parts = urlsplit(url)
    host = parts.hostname or ""
    if parts.username or parts.password or parts.query or parts.fragment or any(c.isspace() for c in url):
        fail(f"{what} must not carry credentials, a query, a fragment or spaces")
    if parts.scheme == "http" and local and host in LOCAL:
        return host
    if parts.scheme != "https" or "." not in host:
        fail(f"{what} must be a public https address")
    return host


def base_package():
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "dist"
        subprocess.run(["bash", str(ROOT / "scripts/build-dist.sh"), str(out)], check=True, capture_output=True)
        with zipfile.ZipFile(out / "dump-this-openai.zip") as archive:
            return {name: archive.read(name) for name in archive.namelist() if not name.endswith("/")}


def dumps(value):
    return (json.dumps(value, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def to_codex_layout(files, manifest, openai, server):
    native = {key: value for key, value in manifest.items() if key not in ("$schema", "extensions")}
    native["skills"] = "./skills/"
    native["mcpServers"] = "./.mcp.json"
    native["interface"] = openai["interface"]
    native["extensions"] = {"com.openai": {key: value for key, value in openai.items() if key != "interface"}}
    del files["plugin.json"]
    files[".codex-plugin/plugin.json"] = dumps(native)
    files[".mcp.json"] = dumps({"mcpServers": {SERVER: server}})


def build(args):
    host = check_url(args.mcp_url, args.local, "--mcp-url")
    if urlsplit(args.mcp_url).path != "/mcp":
        fail("--mcp-url must end in /mcp")
    if args.submission:
        if args.local or args.mcp_url != f"https://{PRODUCTION_HOST}/mcp":
            fail(f"a submission needs the real public server, {PRODUCTION_HOST}")
        if not args.demo_url:
            fail("a submission needs --demo-url")
    review = json.loads((ROOT / "openai/review.json").read_text(encoding="utf-8"))
    cases = review["test_cases"]
    if len(cases["positive"]) != 5 or len(cases["negative"]) != 3:
        fail("review needs exactly five positive and three negative cases")

    files = base_package()
    manifest = json.loads(files["plugin.json"])
    openai = manifest["extensions"]["com.openai"]
    openai["interface"].update(LISTING)
    openai["review"] = {"test_cases": cases}
    if args.demo_url:
        demo = check_url(args.demo_url, False, "--demo-url")
        if args.submission and (demo.startswith("example.") or ".example." in demo or demo.endswith((".invalid", ".test", ".localhost")) or demo.replace(".", "").isdigit()):
            fail("--demo-url must be a real recording")
        openai["review"]["demo_recording_url"] = args.demo_url
    openai["publication"] = {"release_notes": review["release_notes"]}
    server = {"type": "streamable-http", "url": args.mcp_url}
    if args.submission or args.codex_layout:
        server["extensions"] = {"com.openai": {"auth": {"type": "none"}}}
        to_codex_layout(files, manifest, openai, server)
    else:
        files["plugin.json"] = dumps(manifest)
        files["mcp.json"] = dumps({
            "$schema": "https://agent-plugins.org/schemas/1.0.0/mcp.schema.json",
            "mcpServers": {SERVER: server},
        })
    skill = files[SKILL_FILE].decode("utf-8")
    if skill.count(ANCHOR) != 1:
        fail("SKILL.md changed: the catalog section has no single place to go")
    files[SKILL_FILE] = skill.replace(ANCHOR, SECTION + ANCHOR).encode("utf-8")
    guide = (ROOT / "openai/catalog.md").read_text(encoding="utf-8")
    files["skills/dump-this/recipes/catalog.md"] = guide.replace("{{SKILL_VERSION}}", manifest["version"]).encode("utf-8")

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    target = out / NAME
    with zipfile.ZipFile(target, "w") as archive:
        for name in sorted(files):
            info = zipfile.ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, files[name])
    print(f"openai-edition: {target} sha256 {hashlib.sha256(target.read_bytes()).hexdigest()}")


def main():
    parser = argparse.ArgumentParser(description="Build the OpenAI edition: the skill plus the optional catalog server.")
    parser.add_argument("--mcp-url", required=True)
    parser.add_argument("--demo-url")
    parser.add_argument("--out", default=str(ROOT / "dist-openai"))
    parser.add_argument("--local", action="store_true", help="allow http on localhost, for testing only")
    parser.add_argument("--submission", action="store_true", help="refuse anything the review would reject")
    parser.add_argument("--codex-layout", action="store_true", help="build the layout the submission uses, for testing")
    build(parser.parse_args())


if __name__ == "__main__":
    main()
