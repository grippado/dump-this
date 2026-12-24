#!/usr/bin/env bash
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
chrome="${CHROME_BIN:-}"
if [ -z "$chrome" ]; then
  for c in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" google-chrome chromium chromium-browser; do
    if [ -x "$c" ] || command -v "$c" >/dev/null 2>&1; then chrome="$c"; break; fi
  done
fi
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }

python3 -I "$root/scripts/build-site.py" --check; check "generated pages match scripts/build-site.py" "$?"

python3 -I - "$root" <<'PY'
import re, sys
from pathlib import Path
from urllib.parse import urlsplit
root = Path(sys.argv[1]); site = root / "site"
blob = "https://github.com/grippado/dump-this/blob/main/"
bad = []
pages = [site / "index.html", site / "pt-BR/index.html", site / "marketplace/index.html", site / "pt-BR/marketplace/index.html"]
for page in pages:
    text = page.read_text(encoding="utf-8")
    for ref in re.findall(r'(?:href|src)="([^"]+)"', text):
        if ref.startswith("#") or ref.startswith("mailto:"):
            continue
        if ref.startswith(blob):
            path = urlsplit(ref[len(blob):]).path
            if not (root / path).exists():
                bad.append(f"{page.relative_to(root)} -> {ref}")
        elif ref.startswith("https://grippado.github.io/dump-this/") or ref == "https://github.com/grippado/dump-this":
            continue
        elif ref.startswith("http"):
            bad.append(f"{page.relative_to(root)} external {ref}")
        else:
            target = (page.parent / urlsplit(ref).path).resolve()
            if target.is_dir():
                target = target / "index.html"
            if not target.is_file():
                bad.append(f"{page.relative_to(root)} -> {ref}")
for b in bad:
    print("  " + b)
sys.exit(1 if bad else 0)
PY
check "every link and asset resolves; no third-party URL" "$?"

grep -q 'hreflang="pt-BR"' "$root/site/index.html" && grep -q 'hreflang="en"' "$root/site/pt-BR/index.html"; check "language switch present on both landings" "$?"
grep -q 'aria-current="page"' "$root/site/marketplace/index.html"; check "Marketplace is in the main navigation and marked current" "$?"
grep -q 'Roadmap' "$root/site/marketplace/index.html" && grep -q 'class="card soon"' "$root/site/marketplace/index.html"; check "post-release items are flagged as roadmap, not available" "$?"
grep -Eiq 'registry|backend' "$root/site/marketplace/index.html" && grep -q 'no registry backend\|There is no registry backend' "$root/site/marketplace/index.html"; check "states there is no registry backend" "$?"

if [ -z "$chrome" ]; then echo "skip browser checks: no Chrome found"; echo "$ok ok, $bad failed, browser skipped"; [ "$bad" = 0 ]; exit; fi

work="$(mktemp -d)"
mkdir -p "$work/profile"
port=$((20000 + RANDOM % 20000))
(cd "$root/site" && exec python3 -I -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1) &
srv=$!
trap 'kill $srv 2>/dev/null' EXIT
sleep 1

probe='<script>
window.addEventListener("load",function(){var out=[],pending=0;
["/","/pt-BR/","/marketplace/","/pt-BR/marketplace/"].forEach(function(u,i){
var f=document.createElement("iframe");f.width=360;f.height=800;f.style.border=0;f.src=u;
f.onload=function(){var d=f.contentDocument;
out.push("p"+i+"_overflow="+(d.documentElement.scrollWidth<=d.documentElement.clientWidth&&d.documentElement.clientWidth>=340&&d.documentElement.clientWidth<=360));
if(u.indexOf("marketplace")>-1){
var ts=[].slice.call(d.querySelectorAll("[role=tab]"));
ts[0].dispatchEvent(new KeyboardEvent("keydown",{key:"ArrowRight",bubbles:true}));
out.push("p"+i+"_recipes_open="+(!d.getElementById("panel-recipes").hidden&&d.getElementById("panel-styles").hidden&&ts[1].getAttribute("aria-selected")==="true"));
ts[1].dispatchEvent(new KeyboardEvent("keydown",{key:"Home",bubbles:true}));
out.push("p"+i+"_styles_back="+(!d.getElementById("panel-styles").hidden&&d.getElementById("panel-recipes").hidden));
out.push("p"+i+"_cards="+d.querySelectorAll("#panel-recipes .card").length);
out.push("p"+i+"_ctas="+d.querySelectorAll(".ctas .btn").length)}
out.push("p"+i+"_taps="+[].slice.call(d.querySelectorAll(".btn,.tabs button,nav a")).filter(function(e){return e.getClientRects().length}).every(function(e){return e.getBoundingClientRect().height>=44}));
if(++pending===4){var p=document.createElement("pre");p.id="result";p.textContent=out.join(";");document.body.appendChild(p)}};
document.body.appendChild(f)})});
</script>'
printf '<!doctype html><meta charset="utf-8"><body>%s</body>' "$probe" > "$root/site/.probe.html"
dom="$("$chrome" --headless=new --disable-gpu --no-sandbox --user-data-dir="$work/profile" \
  --host-resolver-rules="MAP * ~NOTFOUND, EXCLUDE 127.0.0.1" --virtual-time-budget=6000 \
  --dump-dom "http://127.0.0.1:$port/.probe.html" 2>/dev/null)"
rm -f "$root/site/.probe.html"
res="$(printf '%s' "$dom" | sed -n 's/.*<pre id="result">\([^<]*\)<\/pre>.*/\1/p')"
[ -n "$res" ]; check "browser loaded all four pages offline at 360px" "$?"
has() { printf '%s' "$res" | grep -q "$1"; }
for i in 0 1 2 3; do has "p${i}_overflow=true"; check "page $i has no horizontal overflow at 360px" "$?"; done
for i in 2 3; do
  has "p${i}_recipes_open=true"; check "page $i: ArrowRight opens Recipes and hides Styles" "$?"
  has "p${i}_styles_back=true"; check "page $i: Home returns to Styles" "$?"
  has "p${i}_cards=8"; check "page $i: eight recipe cards" "$?"
  has "p${i}_ctas=4"; check "page $i: four create or contribute calls to action" "$?"
done
for i in 0 1 2 3; do has "p${i}_taps=true"; check "page $i: touch targets at least 44px" "$?"; done
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
