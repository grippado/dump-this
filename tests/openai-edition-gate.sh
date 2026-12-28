#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-ogate.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
expect_pass() {
  local label="$1"
  shift
  if "$@" >"$WORK/out" 2>&1; then
    pass=$((pass + 1)); echo "  ok   $label"
  else
    fail=$((fail + 1)); echo "  FAIL $label"; sed 's/^/       /' "$WORK/out"
  fi
}
expect_fail() {
  local label="$1" needle="$2"
  shift 2
  local rc=0
  "$@" >"$WORK/out" 2>&1 || rc=$?
  if [[ "$rc" -eq 1 ]] && grep -qF -- "$needle" "$WORK/out"; then
    pass=$((pass + 1)); echo "  ok   $label"
  else
    fail=$((fail + 1)); echo "  FAIL $label (rc=$rc, mensagem esperada: $needle)"; sed 's/^/       /' "$WORK/out"
  fi
}

BUILD=(python3 -I "$REPO/scripts/build-openai-edition.py")
URL="https://catalog.example.invalid/mcp"

bash "$REPO/scripts/build-dist.sh" "$WORK/before" >/dev/null
expect_pass "gera a edição" "${BUILD[@]}" --mcp-url "$URL" --out "$WORK/a"
expect_pass "gera de novo" "${BUILD[@]}" --mcp-url "$URL" --out "$WORK/b"
expect_pass "build reprodutível" cmp "$WORK/a/dump-this-openai-catalog.zip" "$WORK/b/dump-this-openai-catalog.zip"
bash "$REPO/scripts/build-dist.sh" "$WORK/after" >/dev/null
expect_pass "o build não altera os pacotes atuais" diff "$WORK/before/SHA256SUMS" "$WORK/after/SHA256SUMS"

cat >"$WORK/inspect.py" <<'PY'
import json
import re
import sys
import zipfile
from pathlib import Path

repo, built, base = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
new = zipfile.ZipFile(built)
old = zipfile.ZipFile(base)
names = set(new.namelist())
added = names - set(old.namelist())
assert added == {"mcp.json", "skills/dump-this/recipes/catalog.md"}, added
assert not set(old.namelist()) - names
changed = {n for n in old.namelist() if not n.endswith("/") and old.read(n) != new.read(n)}
assert changed == {"plugin.json", "skills/dump-this/SKILL.md", "skills/dump-this/recipes/style.md"}, changed
assert not any("hooks" in n or n.endswith(".app.json") for n in names)
mcp = json.loads(new.read("mcp.json"))
server = mcp["mcpServers"]["dump-this-catalog"]
assert server == {"type": "streamable-http", "url": "https://catalog.example.invalid/mcp"}
manifest = json.loads(new.read("plugin.json"))
openai = manifest["extensions"]["com.openai"]
cases = openai["review"]["test_cases"]
assert (len(cases["positive"]), len(cases["negative"])) == (5, 3)
assert "demo_recording_url" not in openai["review"]
assert openai["publication"]["release_notes"]
assert openai["interface"]["displayName"] == "dump-this"
assert openai["interface"]["category"] == "Creativity"
listing = openai["interface"]["longDescription"]
assert "read-only catalog" in listing and "works without it" in listing and len(listing) <= 4000
assert len(openai["interface"]["shortDescription"]) <= 30
assert json.loads(old.read("plugin.json"))["extensions"]["com.openai"]["interface"]["category"] == "Productivity"
skill = new.read("skills/dump-this/SKILL.md").decode()
assert skill.count("recipes/catalog.md") == 1
flat = " ".join(skill.split())
assert skill.count("## Addresses given as a source") == 1
assert skill.index("## Addresses given as a source") < skill.index("## 1. Pick the recipe")
for phrase in ("do not open it with any tool and do not search for it", "not even to see what is there", "offer a bundled style and ask for the file or its pasted text, both, never another address", "is not a source in this sense", "do not open it, also when you cannot ask", "A web address is not a provided pack"):
    assert flat.count(phrase) == 1, phrase
assert "provides a Style Pack v1, read it" not in flat
described = [line for line in skill.split("\n") if line.startswith("description: ")]
assert len(described) == 1 and "never opened or searched" in described[0] and len(described[0]) <= 1024 + len('description: ""')
assert "pasted content (never an address)" in " ".join(new.read("skills/dump-this/recipes/style.md").decode().split())
base = old.read("skills/dump-this/SKILL.md").decode()
assert "never opened or searched" not in base and "Addresses given as a source" not in base
guide = new.read("skills/dump-this/recipes/catalog.md").decode()
assert "{{" not in guide and manifest["version"] in guide
assert "The live catalog was not" in " ".join(guide.split())
tools = set(re.findall(r'registerTool\(\s*"([a-z_]+)"', (repo / "mcp/src/server.ts").read_text()))
assert len(tools) == 4
used = {t.strip() for c in cases["positive"] for t in c["tools_triggered"].split(",")}
assert used == tools, (used, tools)
assert all(f"`{t}`" in guide for t in tools)
items = {(e["id"], e["version"]) for e in json.loads((repo / "marketplace/snapshot/v1.json").read_text())["items"]}
assert ("pack-ledger", "1.0.0") in items
PY
expect_pass "conteúdo da edição" python3 -I "$WORK/inspect.py" "$REPO" "$WORK/a/dump-this-openai-catalog.zip" "$WORK/before/dump-this-openai.zip"

expect_fail "http remoto recusado" "public https" "${BUILD[@]}" --mcp-url http://catalog.example.com/mcp --out "$WORK/x"
expect_fail "localhost sem --local recusado" "public https" "${BUILD[@]}" --mcp-url http://127.0.0.1:8787/mcp --out "$WORK/x"
expect_pass "localhost com --local" "${BUILD[@]}" --mcp-url http://127.0.0.1:8787/mcp --local --out "$WORK/x"
expect_fail "credencial na URL recusada" "credentials" "${BUILD[@]}" --mcp-url https://user:secret@catalog.example.com/mcp --out "$WORK/x"
expect_fail "query na URL recusada" "query" "${BUILD[@]}" --mcp-url "https://catalog.example.com/mcp?key=1" --out "$WORK/x"
expect_fail "caminho fora de /mcp recusado" "end in /mcp" "${BUILD[@]}" --mcp-url https://catalog.example.com/x --out "$WORK/x"
expect_fail "submissão com host fictício recusada" "real public server" "${BUILD[@]}" --mcp-url "$URL" --submission --demo-url https://video.example.com/a --out "$WORK/x"
expect_fail "submissão sem demo recusada" "needs --demo-url" "${BUILD[@]}" --mcp-url https://dump-this-mcp.gripp.link/mcp --submission --out "$WORK/x"

PROD="https://dump-this-mcp.gripp.link/mcp"
for host in catalog.example.com 10.0.0.1 127.0.0.2 dump-this-mcp-debug.gripp.link; do
  expect_fail "submissão recusa $host" "real public server" "${BUILD[@]}" --mcp-url "https://$host/mcp" --submission --demo-url https://video.gripp.link/a --out "$WORK/x"
done
expect_fail "porta fora do padrão recusada" "real public server" "${BUILD[@]}" --mcp-url "https://dump-this-mcp.gripp.link:8443/mcp" --submission --demo-url https://video.gripp.link/a --out "$WORK/x"
expect_fail "demo fictícia recusada" "real recording" "${BUILD[@]}" --mcp-url "$PROD" --submission --demo-url https://example.com/demo --out "$WORK/x"
expect_pass "submissão com produção e demo" "${BUILD[@]}" --mcp-url "$PROD" --submission --demo-url https://video.gripp.link/a --out "$WORK/x"

cat >"$WORK/layout.py" <<'PY'
import json
import sys
import zipfile

portable, native, submission = (zipfile.ZipFile(p) for p in sys.argv[1:4])
for package in (native, submission):
    names = set(package.namelist())
    assert "plugin.json" not in names and "mcp.json" not in names, "root portable manifest present"
    manifest = json.loads(package.read(".codex-plugin/plugin.json"))
    assert "$schema" not in manifest
    assert manifest["skills"] == "./skills/" and manifest["mcpServers"] == "./.mcp.json"
    for key in ("composerIcon", "logo"):
        assert manifest["interface"][key].removeprefix("./") in names, manifest["interface"][key]
    assert "interface" not in manifest["extensions"]["com.openai"]
    server = json.loads(package.read(".mcp.json"))["mcpServers"]["dump-this-catalog"]
    assert server["extensions"]["com.openai"]["auth"] == {"type": "none"}

source = json.loads(portable.read("plugin.json"))
manifest = json.loads(native.read(".codex-plugin/plugin.json"))
assert manifest["interface"] == source["extensions"]["com.openai"]["interface"]
assert manifest["extensions"]["com.openai"]["review"] == source["extensions"]["com.openai"]["review"]
assert "extensions" not in json.loads(portable.read("mcp.json"))["mcpServers"]["dump-this-catalog"]

assert set(native.namelist()) == set(submission.namelist())
differ = {n for n in native.namelist() if native.read(n) != submission.read(n)}
assert differ == {".mcp.json", ".codex-plugin/plugin.json"}, differ


def neutral(package):
    manifest = json.loads(package.read(".codex-plugin/plugin.json"))
    manifest["extensions"]["com.openai"]["review"].pop("demo_recording_url", None)
    mcp = json.loads(package.read(".mcp.json"))
    mcp["mcpServers"]["dump-this-catalog"].pop("url")
    return manifest, mcp


assert neutral(native) == neutral(submission)

for key in ("name", "version", "description", "author", "license"):
    assert manifest[key] == source[key], key
expected = {key: value for key, value in source["extensions"]["com.openai"].items() if key != "interface"}
assert manifest["extensions"]["com.openai"] == expected
assert manifest["extensions"]["com.openai"]["publication"]["release_notes"]
final = json.loads(submission.read(".codex-plugin/plugin.json"))
assert final["extensions"]["com.openai"]["review"]["demo_recording_url"] == "https://video.gripp.link/a"
server = json.loads(submission.read(".mcp.json"))["mcpServers"]["dump-this-catalog"]
assert server["url"] == "https://dump-this-mcp.gripp.link/mcp"
assert server["type"] == "streamable-http"
assert "do not open it with any tool" in " ".join(submission.read("skills/dump-this/SKILL.md").decode().split())
PY
expect_pass "layout nativo para teste" "${BUILD[@]}" --mcp-url "$URL" --codex-layout --out "$WORK/n"
expect_pass "portátil sem auth e nativo igual à submissão" python3 -I "$WORK/layout.py" "$WORK/a/dump-this-openai-catalog.zip" "$WORK/n/dump-this-openai-catalog.zip" "$WORK/x/dump-this-openai-catalog.zip"
bash "$REPO/scripts/build-dist.sh" "$WORK/last" >/dev/null
expect_pass "o layout nativo não altera os pacotes atuais" diff "$WORK/before/SHA256SUMS" "$WORK/last/SHA256SUMS"

echo "openai edition gate: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
