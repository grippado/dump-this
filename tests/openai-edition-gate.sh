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
assert changed == {"plugin.json", "skills/dump-this/SKILL.md"}, changed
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
skill = new.read("skills/dump-this/SKILL.md").decode()
assert skill.count("recipes/catalog.md") == 1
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

expect_pass "só a submissão declara auth" python3 -I -c 'import json,sys,zipfile;s=json.loads(zipfile.ZipFile(sys.argv[1]).read("mcp.json"))["mcpServers"]["dump-this-catalog"];sys.exit(s["extensions"]["com.openai"]["auth"]!={"type":"none"})' "$WORK/x/dump-this-openai-catalog.zip"

echo "openai edition gate: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
