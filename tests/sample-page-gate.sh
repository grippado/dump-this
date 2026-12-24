#!/usr/bin/env bash
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
page="$here/fixtures/sample-page.html"
chrome="${CHROME_BIN:-}"
if [ -z "$chrome" ]; then
  for c in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" google-chrome chromium chromium-browser; do
    if [ -x "$c" ] || command -v "$c" >/dev/null 2>&1; then chrome="$c"; break; fi
  done
fi
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }

grep -Eq 'https?://|//cdn|@import|<link[^>]+href=|<script[^>]+src=' "$page"; check "page has no external URL, link or script src" "$((1 - $? ))"
grep -q 'name="viewport"' "$page"; check "viewport meta present" "$?"
grep -q 'prefers-reduced-motion' "$page"; check "reduced motion respected" "$?"
grep -q ':focus-visible' "$page"; check "visible focus style" "$?"
grep -Eiq 'dumps|publish_page|dumps-bar|dumps-ga' "$page"; check "page does not depend on Dumps" "$((1 - $? ))"
grep -q 'unless the request names one available and allowed' "$root/skills/dump-this/SKILL.md"; check "skill asks before publishing on an ambiguous share" "$?"

if [ -z "$chrome" ]; then echo "skip browser checks: no Chrome found (set CHROME_BIN)"; echo "$ok ok, $bad failed, browser skipped"; [ "$bad" = 0 ]; exit; fi

work="$(mktemp -d)"
profile="$work/profile"
mkdir -p "$profile"
probe='<script>
window.addEventListener("load",function(){var d=document.getElementById("f").contentDocument,r=[],$=function(s){return d.querySelector(s)},all=function(s){return [].slice.call(d.querySelectorAll(s))};
function vis(){return all("#list li").filter(function(l){return !l.hidden}).length}
r.push("overflow360="+(d.documentElement.scrollWidth<=d.documentElement.clientWidth&&d.documentElement.clientWidth>=340&&d.documentElement.clientWidth<=360));
r.push("all="+vis());
var herb=$("[data-f=herb]");herb.focus();herb.click();
r.push("herbs="+vis());
var q=$("#q");q.value="kale";q.dispatchEvent(new Event("input"));
r.push("kale_in_herbs="+vis());
$("[data-f=all]").click();r.push("kale_all="+vis());
q.value="";q.dispatchEvent(new Event("input"));r.push("reset="+vis());
r.push("tabbable="+all("button,input,a[href]").every(function(e){return e.tabIndex>=0}));
r.push("minTap="+all(".chips button").every(function(b){return b.getBoundingClientRect().height>=44}));
var p=document.createElement("pre");p.id="result";p.textContent=r.join(";");document.body.appendChild(p)});
</script>'
python3 -I - "$page" "$work/probe.html" "$probe" <<'PY'
import sys, html
src, dst, probe = sys.argv[1:4]
page = open(src, encoding="utf-8").read()
wrapper = ('<!doctype html><meta charset="utf-8"><body style="margin:0">'
           '<iframe id="f" width="360" height="800" style="border:0" srcdoc="' + html.escape(page, quote=True) + '"></iframe>'
           + probe + '</body>')
open(dst, "w", encoding="utf-8").write(wrapper)
PY
dom="$("$chrome" --headless=new --disable-gpu --no-sandbox --user-data-dir="$profile" \
  --host-resolver-rules="MAP * ~NOTFOUND" --window-size=360,800 --virtual-time-budget=3000 \
  --dump-dom "file://$work/probe.html" 2>/dev/null)"
res="$(printf '%s' "$dom" | sed -n 's/.*<pre id="result">\([^<]*\)<\/pre>.*/\1/p')"
[ -n "$res" ]; check "browser ran the probe offline at 360px" "$?"
has() { printf '%s' "$res" | grep -q "$1"; }
has 'overflow360=true'; check "no horizontal overflow at 360px" "$?"
has 'all=8'; check "8 packets shown at start" "$?"
has 'herbs=2'; check "filter chip narrows to 2 herbs" "$?"
has 'kale_in_herbs=0'; check "search inside a family composes with the filter" "$?"
has 'kale_all=1'; check "search finds kale across all families" "$?"
has 'reset=8'; check "clearing the search restores the list" "$?"
has 'tabbable=true'; check "controls are keyboard reachable" "$?"
has 'minTap=true'; check "touch targets are at least 44px" "$?"
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
