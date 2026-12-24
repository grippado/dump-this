#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$root/prototypes/mixxed-feel"
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }

python3 -I "$root/tools/build-specialists.py" --check >/dev/null 2>&1; check "adapters and gallery match the single source" "$?"
if [ "$(ls "$dir/adapters/claude" | wc -l | tr -d ' ')" = "14" ] && [ "$(ls "$dir/adapters/codex" | wc -l | tr -d ' ')" = "14" ]; then r=0; else r=1; fi; check "8 recipe and 6 style specialists exist for both harnesses" "$r"
if [ "$(ls "$dir"/adapters/claude/recipe-*.md | wc -l | tr -d ' ')" = "8" ] && [ "$(ls "$dir"/adapters/claude/style-*.md | wc -l | tr -d ' ')" = "6" ]; then r=0; else r=1; fi; check "two axes: 8 recipes and 6 styles, not 48 agents" "$r"
! grep -lE '^tools:.*(Agent|Bash|WebFetch|WebSearch|mcp__|Task|Write)' "$dir"/adapters/claude/*.md | grep -q .; check "no specialist can spawn agents, run commands, write files, fetch the web or call connectors" "$?"
! grep -rqE 'https?://' "$dir/adapters"; check "no specialist carries a URL" "$?"
if [ "$(grep -L 'Do not start other agents, run commands, open URLs or publish' "$dir"/adapters/*/*.md | wc -l | tr -d ' ')" = "0" ]; then r=0; else r=1; fi; check "every specialist states it never starts agents or publishes" "$r"
g="$dir/gallery/index.html"
[ "$(grep -o '<article>' "$g" | wc -l | tr -d ' ')" = "3" ] && grep -q 'name="viewport"' "$g" && ! grep -qi '<script\|https\?://' "$g"; check "gallery shows the three contracts, is responsive, has no script and no external request" "$?"
grep -q "not rendered pages" "$g"; check "gallery says it shows contracts, not rendered pages" "$?"
! grep -rqE 'prototypes/mixxed-feel|mixxed-recipe|mixxed-style' "$root/skills" "$root/.claude-plugin" "$root/.agents" "$root/plugin.json"; check "nothing is wired into the skill, the manifests or the version" "$?"
python3 -I - "$dir" <<'PY'
import sys
from pathlib import Path
sys.exit(1 if any(c in p.read_text(encoding="utf-8") for p in Path(sys.argv[1]).rglob("*") if p.is_file() for c in "\u2014\u2013") else 0)
PY
check "no em or en dash" "$?"
cp "$dir/adapters/codex/style-bold.md" "$dir/adapters/codex/style-bold.md.bak"
echo "x" >> "$dir/adapters/codex/style-bold.md"
python3 -I "$root/tools/build-specialists.py" --check >/dev/null 2>&1; [ "$?" != "0" ]; check "drift in a generated file is detected" "$?"
mv "$dir/adapters/codex/style-bold.md.bak" "$dir/adapters/codex/style-bold.md"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
