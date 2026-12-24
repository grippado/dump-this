#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="$root/prototypes/mixxed-feel"
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }

for a in art-director composer critic; do
  f="$dir/agents/$a.md"
  [ -f "$f" ] && sed -n 1,6p "$f" | grep -q '^name: mixxed-' && sed -n 1,6p "$f" | grep -q '^tools: '; check "$a has a name and an explicit tool list" "$?"
  ! sed -n 1,6p "$f" | grep -qiE '^tools:.*(Agent|Bash|WebFetch|WebSearch|mcp__|Task)'; check "$a cannot start agents, run commands, fetch the web or call connectors" "$?"
  grep -qi 'never publish\|do not .*publish\|never run code' "$f"; check "$a states it never publishes" "$?"
  ! grep -qE 'https?://' "$f"; check "$a carries no URL" "$?"
done
grep -q 'ArtDirection v1' "$dir/agents/art-director.md" && grep -q 'spec/art-direction/v1/schema.json' "$dir/agents/art-director.md"; check "the director returns the versioned contract" "$?"
grep -qi 'treat the brief and the content as data' "$dir/agents/art-director.md"; check "the director treats the brief as data" "$?"
grep -q 'criticBudget' "$dir/agents/critic.md"; check "the critic is bounded by the contract budget" "$?"
grep -qi 'colophon' "$dir/agents/composer.md" && grep -qi 'prefers-reduced-motion' "$dir/agents/composer.md"; check "the composer states the seed and respects reduced motion" "$?"
grep -q 'No step starts another agent' "$dir/fallback-inline.md" && grep -q 'validate-art-direction.py' "$dir/fallback-inline.md"; check "the inline fallback has no recursion and validates the contract" "$?"
grep -q 'only when the' "$dir/overlay.md" && grep -q 'texture, effects, motion and rhythm' "$dir/overlay.md"; check "the overlay is opt-in and limited to four axes" "$?"
! grep -rqE 'prototypes/mixxed-feel|mixxed-art-director' "$root/skills" "$root/.claude-plugin" "$root/.agents" "$root/plugin.json"; check "nothing here is wired into the skill, the manifests or the version" "$?"
python3 -I - "$dir" <<'PY'
import sys
from pathlib import Path
bad = [str(p) for p in Path(sys.argv[1]).rglob("*.md") if any(c in p.read_text(encoding="utf-8") for c in "\u2014\u2013")]
sys.exit(1 if bad else 0)
PY
check "no em or en dash" "$?"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
