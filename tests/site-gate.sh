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
ALLOWED_EXTERNAL = {"https://support.claude.com/en/articles/12512180-use-skills-in-claude", "https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory", "https://grippado.github.io/flux/", "https://grippado.github.io/violeet/", "https://grippado.github.io/dumps/", "https://help.openai.com/en/articles/20001066-skills-in-chatgpt", "https://help.openai.com/pt-br/articles/20001066-skills-in-chatgpt", "https://support.claude.com/en/articles/9547008-discover-publish-customize-and-share-artifacts", "https://help.openai.com/en/articles/20001338-managing-chatgpt-sites-for-your-workspace", "https://github.com/grippado/dump-this/pull/37", "https://github.com/grippado/dump-this/blob/96826fbca23ba03fc16318a6367b5213593f98d2/docs/openai-edition.md", "https://github.com/grippado/dump-this/blob/96826fbca23ba03fc16318a6367b5213593f98d2/docs/pt-BR/openai-edition.md"}
bad = []
pages = [site / "index.html", site / "pt-BR/index.html", site / "marketplace/index.html", site / "pt-BR/marketplace/index.html", site / "openai/index.html", site / "pt-BR/openai/index.html"]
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
        elif ref in ALLOWED_EXTERNAL or ref.startswith("https://github.com/grippado/dump-this/releases/"):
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
check "every link and asset resolves; the only external URLs are the three ecosystem sites, the vendor help articles and this repo's release assets" "$?"

for f in index.html pt-BR/index.html; do
  page="$root/site/$f"
  [ "$(grep -o 'href="https://grippado.github.io/\(flux\|violeet\|dumps\)/"' "$page" | sort -u | wc -l | tr -d ' ')" = 3 ]; check "$f: built-with section links Flux, Violeet and Dumps once each" "$?"
  ! grep -Eiq 'violeet-lab|gripp\.link|localhost|cloudflare|token' "$page"; check "$f: no private page, host or credential is exposed" "$?"
  grep -q '<a class="btn primary" href="#install">' "$page"; check "$f: hero primary call to action is unchanged" "$?"
  python3 -I - "$page" <<'PY2'
import sys
t = open(sys.argv[1], encoding="utf-8").read()
sys.exit(0 if t.index('id="built-with"') < t.index("<footer") and t.index('id="install"') < t.index('id="built-with"') else 1)
PY2
  check "$f: built-with section sits after install and before the footer" "$?"
  for a in dump-this.zip SHA256SUMS dump-this-chatgpt.txt; do grep -q "releases/download/v1.6.1/$a\"" "$page"; check "$f: $a points to the v1.6.1 release asset" "$?"; done
  grep -q '<a class="btn primary" href="https://github.com/grippado/dump-this/releases/download/v1.6.1/dump-this.zip">' "$page"; check "$f: a skill ZIP button for ChatGPT" "$?"
  python3 -I -c 'import sys;t=open(sys.argv[1]).read();c=t[t.index("id=\"install-claude-ai\""):t.index("</article>",t.index("id=\"install-claude-ai\""))];sys.exit(0 if c.index("anthropic-plugin-directory")<c.index("dump-this.zip") and "class=\"btn primary\" href=\"https://claude.ai/" in c else 1)' "$page"; check "$f: claude.ai leads with the directory listing, the ZIP is the manual path" "$?"
  ! grep -q 'Settings, Capabilities' "$page"; check "$f: no outdated claude.ai upload path" "$?"
  ! grep -Eq '8[.,]185|8[.,]000' "$page" && grep -q 'help.openai.com' "$page"; check "$f: no stale TXT size warning and the OpenAI help article is linked" "$?"
  ! grep -Eiq 'all plans|todos os planos|every account|toda conta|official catalog is available|catálogo oficial está disponível' "$page"; check "$f: no claim that every plan supports skills or that the official catalog is available" "$?"
  ! grep -Eiq 'quando houver uma release|once a release exists' "$page"; check "$f: no pre-release placeholder text is left" "$?"
  grep -q 'community/dump-this' "$page" && grep -Eq 'docs/(pt-BR/)?community\.md' "$page"; check "$f: the Community build is described and linked to its doc" "$?"
  ! grep -Eiq '(is|está) listed in the (Claude )?directory|(já )?está listada no diretório e' "$page" || grep -Eq 'not listed in the directory yet|ainda não está listada no diretório' "$page"; check "$f: the Community build is not claimed as listed" "$?"
done
st="$root/site/openai/index.html"; sp="$root/site/pt-BR/openai/index.html"
grep -q 'has not been submitted for review. OpenAI has neither approved nor refused it' "$st" && grep -q 'Não foi submetido para revisão. A OpenAI não aprovou nem recusou' "$sp"; check "status page: not submitted and not refused, in both languages" "$?"
grep -q '10 of 18 passed and 8 failed' "$st" && grep -q '10 de 18 passaram e 8 falharam' "$sp" && grep -q '<td>10</td><td>8</td>' "$st" && grep -q '<td>10</td><td>8</td>' "$sp"; check "status page: the table totals match the stated counts" "$?"
grep -q 'This is not the v1.6.1 you download' "$st" && grep -q 'Não é a v1.6.1 que você baixa' "$sp"; check "status page: the tested build is not presented as the release" "$?"
grep -q 'Four stress observations are outside the count' "$st" && grep -q 'Quatro observações de stress ficam fora da conta' "$sp"; check "status page: stress observations are kept apart" "$?"
! grep -Eiq 'violeet-lab|gripp\.link|localhost|/Users/|\btoken' "$st" "$sp"; check "status page: no private host, path or credential" "$?"
for f in index.html pt-BR/index.html; do grep -q 'assets/openai-standalone.svg' "$root/site/$f" && grep -q 'id="openai-status"' "$root/site/$f" && grep -Eq 'Not listed in the OpenAI directory|Não está listado no diretório da OpenAI' "$root/site/$f"; check "$f: own badge, its disclaimer and the status call" "$?"; done
! grep -rq --exclude-dir=examples 'grippado.github.io/dumps/dump-this' "$root/site"; check "no page sends a new install to the legacy Dumps downloads" "$?"
! grep -rqE 'Capabilities, Skills|Recursos, Skills' "$root/site" "$root/docs/agent.md" "$root/docs/pt-BR/agent.md" "$root/README.md" "$root/README.pt-BR.md"; check "no page or install doc teaches the old claude.ai upload path" "$?"
[ -f "$root/site/style-packs/pack.json" ] && [ -f "$root/site/style-packs/schema/v1.json" ]; check "the style pack preview has its pack and schema" "$?"
grep -q 'Alpha, internal use' "$root/site/index.html" && grep -q 'Alpha, uso interno' "$root/site/pt-BR/index.html"; check "Violeet is labeled alpha and internal in both languages" "$?"
grep -q 'requires none of the three' "$root/site/index.html" && grep -q 'não exige nenhum dos três' "$root/site/pt-BR/index.html"; check "both landings state that dump-this needs none of the three" "$?"

grep -q 'hreflang="pt-BR"' "$root/site/index.html" && grep -q 'hreflang="en"' "$root/site/pt-BR/index.html"; check "language switch present on both landings" "$?"
grep -q 'aria-current="page"' "$root/site/marketplace/index.html"; check "Marketplace is in the main navigation and marked current" "$?"
grep -q 'Roadmap' "$root/site/marketplace/index.html" && grep -q 'class="card soon"' "$root/site/marketplace/index.html"; check "post-release items are flagged as roadmap, not available" "$?"
grep -Eiq 'registry|backend' "$root/site/marketplace/index.html" && grep -q 'no registry backend\|There is no registry backend' "$root/site/marketplace/index.html"; check "states there is no registry backend" "$?"

dm="$root/site/examples/interpretations"
for f in classic mixxed-calm-trust mixxed-drama-urgency; do [ -f "$dm/$f.html" ]; check "demo page $f.html is in the site" "$?"; grep -q "href=\"$f.html\"" "$dm/index.html" && grep -q "href=\"../../../examples/interpretations/$f.html\"" "$root/site/pt-BR/examples/interpretations/index.html"; check "demo index links $f.html in en and pt-BR" "$?"; done
if grep -rqE 'https?://|<script|src=|@import' "$dm"/classic.html "$dm"/mixxed-*.html; then r=1; else r=0; fi; check "demo pages need no network or script" "$r"
grep -c '<pre><code>Use the dump-this skill' "$dm/index.html" | grep -q '^3$' && grep -c '<pre><code>Use the dump-this skill' "$root/site/pt-BR/examples/interpretations/index.html" | grep -q '^3$'; check "both demo indexes show the three prompts" "$?"
grep -q 'class="card"><span class="tag">1.5.0</span><h3>Mixxed Feel' "$root/site/marketplace/index.html" && grep -q 'class="card"><span class="tag">1.5.0</span><h3>Mixxed Feel' "$root/site/pt-BR/marketplace/index.html"; check "Mixxed Feel is listed as available in 1.5.0, in both languages" "$?"
if grep -q 'class="card soon"><span class="tag">Roadmap</span><h3>Mixxed Feel' "$root/site/marketplace/index.html"; then r=1; else r=0; fi; check "Mixxed Feel is no longer in the roadmap list" "$r"
grep -q 'Bring Your Own Style' "$root/site/marketplace/index.html" && grep -q 'class="card soon"><span class="tag">Roadmap</span><h3>Bring Your Own' "$root/site/marketplace/index.html"; check "Bring Your Own Style stays on the roadmap" "$?"
for f in "$root/site/marketplace/index.html" "$root/site/pt-BR/marketplace/index.html"; do if grep -Eq 'not run with a model|não foram rodados com modelo' "$f"; then r=0; else r=1; fi; check "$(basename "$(dirname "$f")"): the untested clients are named, not claimed" "$r"; done
for pg in "$root/site/examples/interpretations/index.html" "$root/site/pt-BR/examples/interpretations/index.html"; do
  n="$(basename "$(dirname "$(dirname "$(dirname "$pg")")")")"
  grep -q '<textarea id="prompt-box" class="prompt"' "$pg" && ! grep -q 'readonly\|disabled' "$pg"; check "$n demo: the prompt is an editable textarea" "$?"
  grep -q 'id="copy-prompt"' "$pg" && grep -q 'assets/copy.js' "$pg" && [ -f "$root/site/assets/copy.js" ]; check "$n demo: copy button and script are wired" "$?"
  grep -Eq 'Mixxed Feel' "$pg" && grep -Eq 'Bring Your Own Style / DS' "$pg" && grep -Eq 'roadmap' "$pg"; check "$n demo: Mixxed Feel is available and the style or DS import is marked roadmap" "$?"
  if grep -Eiq 'publish it anywhere|publique em lugar nenhum' "$pg"; then r=0; else r=1; fi; check "$n demo: the prompt asks for a download only, no publishing" "$r"
  if grep -Eq 'https?://[^"]*(openai|anthropic)\.com[^"]*(sk-|key=)' "$pg"; then r=1; else r=0; fi; check "$n demo: no key or private endpoint" "$r"
done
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
["/","/pt-BR/","/marketplace/","/pt-BR/marketplace/","/examples/interpretations/","/pt-BR/examples/interpretations/","/examples/interpretations/classic.html","/examples/interpretations/mixxed-calm-trust.html","/examples/interpretations/mixxed-drama-urgency.html","/openai/","/pt-BR/openai/"].forEach(function(u,i){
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
if(i<2){out.push("p"+i+"_cmds="+[].slice.call(d.querySelectorAll(".cmd pre")).filter(function(e){return e.scrollWidth<=e.clientWidth&&!e.parentNode.querySelector(".copy").hidden}).length)}
out.push("p"+i+"_taps="+[].slice.call(d.querySelectorAll(".btn,.tabs button,nav a,.more,.links a,.copy")).filter(function(e){return e.getClientRects().length}).every(function(e){return e.getBoundingClientRect().height>=44}));
if(++pending===11){var p=document.createElement("pre");p.id="result";p.textContent=out.join(";");document.body.appendChild(p)}};
document.body.appendChild(f)})});
</script>'
printf '<!doctype html><meta charset="utf-8"><body>%s</body>' "$probe" > "$root/site/.probe.html"
dom="$("$chrome" --headless=new --disable-gpu --no-sandbox --user-data-dir="$work/profile" \
  --host-resolver-rules="MAP * ~NOTFOUND, EXCLUDE 127.0.0.1" --virtual-time-budget=6000 \
  --dump-dom "http://127.0.0.1:$port/.probe.html" 2>/dev/null)"
rm -f "$root/site/.probe.html"
res="$(printf '%s' "$dom" | sed -n 's/.*<pre id="result">\([^<]*\)<\/pre>.*/\1/p')"
[ -n "$res" ]; check "browser loaded all eleven pages offline at 360px" "$?"
has() { printf '%s' "$res" | grep -q "$1"; }
for i in 0 1 2 3 4 5 6 7 8 9 10; do has "p${i}_overflow=true"; check "page $i has no horizontal overflow at 360px" "$?"; done
for i in 0 1; do has "p${i}_cmds=4"; check "page $i: four commands fit at 360px, each with a copy button" "$?"; done
for i in 2 3; do
  has "p${i}_recipes_open=true"; check "page $i: ArrowRight opens Recipes and hides Styles" "$?"
  has "p${i}_styles_back=true"; check "page $i: Home returns to Styles" "$?"
  has "p${i}_cards=8"; check "page $i: eight recipe cards" "$?"
  has "p${i}_ctas=4"; check "page $i: four create or contribute calls to action" "$?"
done
for i in 0 1 2 3 4 5 6 7 8 9 10; do has "p${i}_taps=true"; check "page $i: touch targets at least 44px" "$?"; done
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
