#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }

python3 -I "$root/skills/dump-this/mixxed-feel/validate.py" >/dev/null; check "the three examples validate" "$?"
python3 -I "$root/tools/validate-style-pack.py" "$root/skills/dump-this/style-packs" >/dev/null; check "Style Pack v1 files still validate unchanged" "$?"

python3 -I - "$root" <<'PY'
import json, sys
from pathlib import Path
root = Path(sys.argv[1])
docs = [json.loads(p.read_text()) for p in sorted((root / "spec/art-direction/v1/examples").glob("*.json"))]
statements = {d["concept"]["statement"] for d in docs}
signatures = {d["concept"]["signatureElement"] for d in docs}
seeds = {d["seed"] for d in docs}
contents = {(d["input"]["intent"], d["input"]["recipe"]) for d in docs}
styles = {d["input"]["style"] for d in docs}
sys.exit(0 if len(statements) == len(signatures) == len(seeds) == len(docs) == 3 and len(contents) == 1 and len(styles) == 3 else 1)
PY
check "same content, three distinct interpretations with distinct seeds" "$?"

work="$(mktemp -d)"
base="$root/spec/art-direction/v1/examples/seed-library-mixxed-calm.json"
mutate() {
  python3 -I - "$base" "$work/$1.json" "$2" <<'PY'
import json, sys
src, dst, code = sys.argv[1:4]
d = json.load(open(src))
exec(code)
json.dump(d, open(dst, "w"))
PY
  [ -s "$work/$1.json" ] || return 1
  python3 -I "$root/skills/dump-this/mixxed-feel/validate.py" "$work/$1.json" >"$work/$1.out" 2>&1
  [ "$?" != "0" ] && grep -q "invalid$" "$work/$1.out"
}
mutate no-invariants 'del d["invariants"]'; check "rejects a contract without invariants" "$?"
mutate low-contrast 'd["constraints"]["minContrastRatio"] = 3'; check "rejects contrast below 4.5" "$?"
mutate ignore-motion 'd["constraints"]["reducedMotion"] = "ignore"'; check "rejects ignoring reduced motion" "$?"
mutate wide-viewport 'd["constraints"]["minViewportPx"] = 480'; check "rejects a minimum viewport above 360px" "$?"
mutate small-touch 'd["constraints"]["minTouchPx"] = 30'; check "rejects touch targets below 44px" "$?"
mutate bad-style 'd["input"]["style"] = "sixth"'; check "rejects an unknown style" "$?"
mutate mixxed-no-mode 'del d["input"]["mixxedMode"]'; check "rejects mixxed-feel without a mode" "$?"
mutate pack-on-wrong-style 'd["input"]["stylePack"] = "field-notes"'; check "rejects a style pack outside the byos style" "$?"
mutate short-seed 'd["seed"] = "ab"'; check "rejects a seed that is too short" "$?"
mutate extra-field 'd["publish"] = True'; check "rejects unknown fields such as a publish request" "$?"
mutate url-in-text 'd["roles"]["motion"] = "load https://example.com/x.js for the effect"'; check "rejects a URL inside any text" "$?"
mutate script-in-text 'd["sections"][0]["direction"] = "inject a <script> tag into the hero section"'; check "rejects executable-looking text" "$?"
mutate derived-elsewhere 'd["concept"]["derivedFrom"] = "brief"'; check "rejects a concept not derived from the content" "$?"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
