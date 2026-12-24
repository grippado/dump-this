#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

gen() {
  local out="$1"; shift
  python3 -I "$root/skills/dump-this/mixxed-feel/sample.py" --recipe dashboard --id seed-gate --intent "Show the spring seed inventory" --audience "Home gardeners" --concept "A quiet greenhouse ledger of labelled jars." --signature "Packet cards styled as stoppered jars" "$@" >"$out" 2>"$out.err"
}
valid() { python3 -I "$root/skills/dump-this/mixxed-feel/validate.py" "$1" >/dev/null 2>&1; }
refused() { local out="$1"; shift; gen "$out" "$@"; [ "$?" = "2" ] && grep -q '^refused:' "$out.err" && [ ! -s "$out" ]; }

gen "$work/a.json" --primary calm --secondary curiosity --intensity 3 --seed mx-4821; check "sampler runs for a direct Mixxed Feel" "$?"
valid "$work/a.json"; check "the sampled contract validates as ArtDirection v1" "$?"
gen "$work/a2.json" --primary calm --secondary curiosity --intensity 3 --seed mx-4821; cmp -s "$work/a.json" "$work/a2.json"; check "same inputs and seed give byte-identical contracts" "$?"
gen "$work/b.json" --primary calm --secondary curiosity --intensity 3 --seed mx-9017; ! cmp -s "$work/a.json" "$work/b.json"; check "another seed gives a different contract" "$?"
valid "$work/b.json"; check "the other seed also validates" "$?"

n() { python3 -I -c "import json,sys;print(len(json.load(open(sys.argv[1]))['freedom']))" "$1"; }
gen "$work/i1.json" --primary drama --intensity 1 --seed mx-0001; gen "$work/i5.json" --primary drama --intensity 5 --seed mx-0001
[ "$(n "$work/i1.json")" -lt "$(n "$work/i5.json")" ]; check "higher intensity opens more axes of freedom" "$?"
valid "$work/i1.json" && valid "$work/i5.json"; check "lowest and highest intensity validate" "$?"

gen "$work/o.json" --primary trust --intensity 4 --style bold --mode overlay --seed mx-7777; check "an explicit overlay request on an explicit style is honored" "$?"
python3 -I - "$work/o.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
axes = {f["axis"] for f in d["freedom"]}
sys.exit(0 if d["input"]["style"] == "bold" and d["input"]["mixxedMode"] == "overlay" and axes <= {"texture", "effects", "motion", "rhythm"} else 1)
PY
check "overlay keeps the explicit style and only varies texture, effects, motion and rhythm" "$?"
valid "$work/o.json"; check "the overlay contract validates" "$?"

python3 -I - "$work/a.json" "$root/skills/dump-this/mixxed-feel/library.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); lib = json.load(open(sys.argv[2]))
allowed = {o for e in ("calm", "curiosity") for axis in lib["emotions"][e].values() for o in axis}
sys.exit(0 if all(set(f["range"]) <= allowed and len(set(f["range"])) == len(f["range"]) for f in d["freedom"]) else 1)
PY
check "every sampled option comes from the library of the chosen feelings, without repeats" "$?"
python3 -I - "$work/a.json" <<'PY'
import json, re, sys
t = open(sys.argv[1]).read()
c = json.loads(t)["constraints"]
sys.exit(0 if not re.search(r"https?://|<script", t) and c["minContrastRatio"] >= 4.5 and c["reducedMotion"] == "respect" and c["keyboard"] == "required" and c["minViewportPx"] <= 360 and c["minTouchPx"] >= 44 else 1)
PY
check "limits stay: contrast, reduced motion, keyboard, 360px, touch, no URL or script" "$?"

refused "$work/r1.json" --primary angry --seed mx-4821; check "refuses an unknown feeling" "$?"
refused "$work/r2.json" --primary calm --seed ab; check "refuses a short seed" "$?"
refused "$work/r3.json" --primary calm --seed mx-4821 --intensity 9; check "refuses an intensity outside 1 to 5" "$?"
refused "$work/r4.json" --primary calm --seed mx-4821 --style bold --mode direct; check "refuses a direct Mixxed Feel over an explicit style" "$?"
refused "$work/r5.json" --primary calm --seed mx-4821 --style mixxed-feel --mode overlay; check "refuses an overlay when Mixxed Feel is the style itself" "$?"
refused "$work/r7.json" --primary calm --seed mx-4821 --style bold; check "an explicit style without an overlay request is never varied" "$?"
refused "$work/r6.json" --primary calm --seed mx-4821 --style sixth; check "refuses an unknown style" "$?"

for s in mx-1001 mx-1002 mx-1003; do gen "$work/t-$s.json" --primary joy --secondary drama --intensity 4 --seed "$s"; done
python3 -I - "$work"/t-mx-100*.json <<'PY'
import json, sys
docs = [json.load(open(p)) for p in sys.argv[1:]]
sys.exit(0 if len({json.dumps(d["freedom"], sort_keys=True) for d in docs}) == 3 else 1)
PY
check "three seeds on the same content give three different interpretations" "$?"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
