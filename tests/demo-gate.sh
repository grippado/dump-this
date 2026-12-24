#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
d="$root/prototypes/mixxed-feel/demo"
pass=0; fail=0
check() { if [ "$2" = 0 ]; then pass=$((pass+1)); echo "ok   $1"; else fail=$((fail+1)); echo "FAIL $1"; fi; }
pages="classic mixxed-calm-trust mixxed-drama-urgency"
for p in $pages; do
  if [ -f "$d/$p.html" ]; then r=0; else r=1; fi; check "$p.html exists" "$r"
  grep -q "href=\"$p.html\"" "$d/index.html"; check "the index links $p.html" "$?"
done
if grep -rqE 'https?://|<script|src=|@import' "$d"; then r=1; else r=0; fi; check "no external request, script or source in the demo" "$r"
for p in $pages; do grep -q 'name="viewport"' "$d/$p.html" && grep -q ':focus-visible' "$d/$p.html"; check "$p has a viewport and a visible focus style" "$?"; done
grep -c 'Lanterna' "$d"/*.html | grep -q ':0' && r=1 || r=0; check "every page carries the same fictional content" "$r"
if [ "$(grep -c 'Use the dump-this skill' "$d/index.html")" = 3 ]; then r=0; else r=1; fi; check "the index shows the three prompts" "$r"
python3 -I - "$d" <<'PY'
import sys
from pathlib import Path
bad = [f.name for f in Path(sys.argv[1]).glob("*.html") if any(c in f.read_text(encoding="utf-8") for c in "\u2014\u2013")]
sys.exit(1 if bad else 0)
PY
check "no em or en dash" "$?"
if grep -rqE '/Users/|/home/|@[a-z0-9-]+\.(com|dev|io)' "$d"; then r=1; else r=0; fi; check "no machine path or address" "$r"
echo "$pass ok, $fail failed"
[ "$fail" = 0 ]
