#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-mixxed.XXXXXX")"
trap 'rm -rf "$work"' EXIT
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }
recipe="$root/skills/dump-this/recipes/mixxed-feel.md"
args=(--primary calm --secondary trust --intensity 3 --recipe report --seed spring-1 --id demo --intent "Quarterly review" --audience "Board" --concept "Quiet ledger" --signature "Margin notes from the findings")

[ -f "$recipe" ]; check "the Mixxed Feel recipe is part of the skill" "$?"
grep -q 'recipes/mixxed-feel.md' "$root/skills/dump-this/SKILL.md" && grep -q 'mixxed-feel.md' "$root/skills/dump-this/recipes/style.md"; check "SKILL.md and style.md send the reader to it only on request" "$?"
grep -q 'No overlay without the request' "$recipe" && grep -q 'starts another agent' "$root/skills/dump-this/recipes/specialists.md"; check "the recipe keeps the overlay rule and the routing file forbids other agents" "$?"
for needle in '4.5:1' '360px' 'prefers-reduced-motion' '44px' 'keyboard'; do grep -q -- "$needle" "$recipe"; check "the recipe states the limit: $needle" "$?"; done
! grep -qi 'dumps' "$recipe"; check "the recipe stays publisher neutral" "$?"

sample="$root/skills/dump-this/recipes/../mixxed-feel/sample.py"
python3 -I "$sample" "${args[@]}" > "$work/a.json"; check "the documented sampler path resolves from the recipe folder and runs" "$?"
python3 -I "$root/skills/dump-this/mixxed-feel/validate.py" "$work/a.json" >/dev/null; check "its contract validates against ArtDirection v1" "$?"
python3 -I "$sample" "${args[@]}" | cmp -s - "$work/a.json"; check "the same seed and inputs give the same contract" "$?"
python3 -I "$sample" "${args[@]}" --style classic >/dev/null 2>&1; [ "$?" != 0 ]; check "an explicit style without an overlay request is refused" "$?"
python3 -I "$sample" "${args[@]}" --style classic --mode overlay > "$work/o.json"; check "an overlay on an explicit style is accepted" "$?"
python3 -I - "$work/o.json" <<'PY'
import json, sys
c = json.load(open(sys.argv[1]))
axes = {f["axis"] for f in c["freedom"]}
sys.exit(0 if axes <= {"texture", "effects", "motion", "rhythm"} else 1)
PY
check "an overlay opens only texture, effects, motion and rhythm" "$?"

"$root/scripts/build-dist.sh" "$work/dist" >/dev/null 2>&1; check "the dist build succeeds" "$?"
mkdir -p "$work/z1" "$work/z2"
unzip -q "$work/dist/dump-this.zip" -d "$work/z1" && unzip -q "$work/dist/dump-this-openai.zip" -d "$work/z2"
for f in "$work/z1/dump-this/mixxed-feel/sample.py" "$work/z1/dump-this/mixxed-feel/library.json" "$work/z1/dump-this/recipes/mixxed-feel.md" "$work/z2/skills/dump-this/mixxed-feel/sample.py"; do [ -f "$f" ]; check "packaged: ${f#$work/}" "$?"; done
(cd "$work/z1/dump-this/recipes" && python3 -I ../mixxed-feel/sample.py "${args[@]}") | cmp -s - "$work/a.json"; check "the sampler run from the unzipped claude.ai ZIP gives the same contract" "$?"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
