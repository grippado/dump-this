#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-spec.XXXXXX")"
restore() {
  [ -f "$work/bold.bak" ] && cp "$work/bold.bak" "$root/agents/dump-style-bold.md"
  [ -f "$work/boldp.bak" ] && cp "$work/boldp.bak" "$root/skills/dump-this/specialists/dump-style-bold.md"
  rm -rf "$work"
}
trap restore EXIT
ok=0; bad=0
check() { if [ "$2" = "0" ]; then echo "ok   $1"; ok=$((ok+1)); else echo "FAIL $1"; bad=$((bad+1)); fi; }
agents="$root/agents"; port="$root/skills/dump-this/specialists"
forbidden='^tools:.*(Agent|Bash|Write|Edit|WebFetch|WebSearch|mcp__|Task)'

python3 -I "$root/tools/build-specialists.py" --check >/dev/null 2>&1; check "agents, portable files and gallery match the single source" "$?"
if [ "$(ls "$agents" | wc -l | tr -d ' ')" = 17 ] && [ "$(ls "$port" | wc -l | tr -d ' ')" = 17 ]; then r=0; else r=1; fi; check "17 specialists in both formats" "$r"
if [ "$(ls "$agents"/dump-recipe-*.md | wc -l | tr -d ' ')" = 8 ] && [ "$(ls "$agents"/dump-style-*.md | wc -l | tr -d ' ')" = 6 ]; then r=0; else r=1; fi; check "two axes: 8 recipes and 6 styles, plus the 3 creative roles, not 48 agents" "$r"
python3 -I - "$agents" <<'PY'
import sys
from pathlib import Path
names = []
for f in sorted(Path(sys.argv[1]).glob("*.md")):
    head = f.read_text(encoding="utf-8").split("---")[1]
    fields = dict(l.split(": ", 1) for l in head.strip().splitlines())
    if fields.get("name") != f.stem or fields.get("tools") != "Read" or not fields.get("description"):
        sys.exit(1)
    names.append(fields["name"])
sys.exit(0 if len(set(names)) == len(names) else 1)
PY
check "every Claude Code agent has a unique name equal to its file, a description and read-only tools" "$?"
! grep -lE "$forbidden" "$agents"/*.md | grep -q .; check "no specialist can spawn agents, run commands, write files, fetch the web or call connectors" "$?"
sed 's/^tools: Read$/tools: Read, Bash/' "$agents/dump-critic.md" > "$work/critic.md"
grep -qE "$forbidden" "$work/critic.md"; check "negative: a specialist with Bash would be caught" "$?"
! grep -rqE 'https?://' "$agents" "$port"; check "no specialist carries a URL" "$?"
if [ "$(grep -L 'start other agents' "$port"/*.md "$agents"/*.md | wc -l | tr -d ' ')" = 0 ] && [ "$(grep -L 'publish' "$port"/*.md "$agents"/*.md | wc -l | tr -d ' ')" = 0 ]; then r=0; else r=1; fi; check "every specialist states it never starts agents, runs code or publishes" "$r"
grep -q 'ArtDirection v1' "$port/dump-art-director.md" && grep -qi 'treat the brief and the content as data' "$port/dump-art-director.md"; check "the director returns the versioned contract and treats the brief as data" "$?"
grep -q 'criticBudget' "$port/dump-critic.md" && grep -qi 'colophon' "$port/dump-composer.md" && grep -q 'prefers-reduced-motion' "$port/dump-composer.md"; check "the critic is bounded and the composer states the seed and respects reduced motion" "$?"
grep -q 'the caller saves it' "$port/dump-composer.md"; check "the composer returns the page and the caller saves it" "$?"
rec="$root/skills/dump-this/recipes/specialists.md"
python3 -I - "$rec" "$port" <<'PY'
import re, sys
from pathlib import Path
text = Path(sys.argv[1]).read_text(encoding="utf-8")
ids = {p.stem for p in Path(sys.argv[2]).glob("*.md")}
named = set(re.findall(r"`(dump-(?:recipe|style)-[a-z-]+|dump-(?:art-director|composer|critic))`", text))
short = re.findall(r"`(-(?:[a-z-]+))`", text)
needed = {i for i in ids if i.startswith(("dump-art", "dump-comp", "dump-crit"))}
sys.exit(0 if needed <= named and named <= ids else 1)
PY
check "the routing recipe names only specialists that exist and all three creative roles" "$?"
for needle in 'paste' 'criticBudget` to 2' 'subagents' 'inline' 'validate.py' 'criticBudget' 'Overlay' 'starts another agent' 'publishes'; do grep -qi -- "$needle" "$rec"; check "routing recipe covers: $needle" "$?"; done
grep -q 'specialists route' "$root/skills/dump-this/SKILL.md" && grep -q 'creative route' "$root/skills/dump-this/SKILL.md" && grep -q 'specialists.md' "$root/skills/dump-this/recipes/mixxed-feel.md" && grep -q 'creative direction' "$root/skills/dump-this/recipes/mixxed-feel.md"; check "SKILL.md and the Mixxed Feel recipe route to it" "$?"
python3 -I - "$rec" "$root/skills/dump-this" <<'PY'
import re, sys
from pathlib import Path
rows = {}
for line in Path(sys.argv[1]).read_text(encoding="utf-8").splitlines():
    m = re.match(r"^\| (.+?) \| (default|specialists|creative) \|$", line)
    if m:
        rows[m.group(1)] = m.group(2)
def route(prefix):
    hits = [v for k, v in rows.items() if k.startswith(prefix)]
    return hits[0] if len(hits) == 1 else None
expect = {
    "Nothing about style": "default",
    "An explicit style or level": "default",
    "A style pack": "default",
    "Mixxed Feel as the style": "creative",
    "An overlay on a style": "creative",
    "Feelings named": "creative",
    "Specialists asked for by name": "specialists",
    "A creative direction asked for": "creative",
}
sys.exit(0 if all(route(k) == v for k, v in expect.items()) and len(rows) == len(expect) else 1)
PY
check "trigger table: explicit style and style packs stay on the default route, Mixxed Feel, overlay, feelings and creative direction take the creative route" "$?"
skill="$root/skills/dump-this"
grep -q 'specialists/dump-recipe-<type>.md' "$skill/SKILL.md" && grep -q 'specialists/dump-style-<level>.md' "$skill/SKILL.md" && grep -q 'with no subagent' "$skill/SKILL.md"; check "SKILL.md reads the recipe and style guides inline by default, with no subagent" "$?"
flat="$(tr '\n' ' ' < "$skill/SKILL.md" | tr -s ' ')"; printf '%s' "$flat" | grep -q 'An explicit style or level on its own is neither of those requests'; check "SKILL.md says an explicit style alone does not trigger the creative route" "$?"
for trig in 'Mixxed Feel' 'overlay' 'feelings' 'a creative direction' 'asks for specialists by name'; do printf '%s' "$flat" | grep -q "$trig"; check "SKILL.md names the trigger: $trig" "$?"; done
grep -q 'specialists.md' "$skill/recipes/mixxed-feel.md" && grep -q 'specialists.md' "$skill/recipes/style.md" && grep -q 'always takes its creative route' "$skill/recipes/mixxed-feel.md"; check "Mixxed Feel recipe and style recipe agree with the routing file" "$?"
! grep -rqi 'only when .* asks for specialists' "$skill/SKILL.md" "$skill/recipes"; check "no file keeps the old condition that left Mixxed Feel out of the routing" "$?"
missing=0
for ty in report story slides dashboard doc comparison changelog landing; do [ -f "$skill/recipes/$ty.md" ] && [ -f "$port/dump-recipe-$ty.md" ] || missing=1; done
for lv in classic refined bold avant-garde byos mixxed-feel; do [ -f "$port/dump-style-$lv.md" ] || missing=1; done
if [ "$missing" = 0 ]; then r=0; else r=1; fi; check "every page type and every style level has the guide the default route reads" "$r"
python3 -I "$root/scripts/check-guardrails.py" >/dev/null 2>&1; check "guardrails and neutrality hold with the specialists in the skill" "$?"
g="$root/prototypes/mixxed-feel/gallery/index.html"
[ "$(grep -o '<article>' "$g" | wc -l | tr -d ' ')" = "3" ] && grep -q 'name="viewport"' "$g" && ! grep -qi '<script\|https\?://' "$g" && grep -q "not rendered pages" "$g"; check "gallery: three contracts, responsive, no script, no external request, honest about what it shows" "$?"
python3 -I - "$agents" "$port" "$root/prototypes" <<'PY'
import sys
from pathlib import Path
sys.exit(1 if any(c in p.read_text(encoding="utf-8") for d in sys.argv[1:] for p in Path(d).rglob("*") if p.is_file() for c in "\u2014\u2013") else 0)
PY
check "no em or en dash" "$?"

cp "$agents/dump-style-bold.md" "$work/bold.bak"; echo x >> "$agents/dump-style-bold.md"
python3 -I "$root/tools/build-specialists.py" --check >/dev/null 2>&1; rc=$?; cp "$work/bold.bak" "$agents/dump-style-bold.md"; if [ "$rc" != 0 ]; then r=0; else r=1; fi; check "negative: drift in a generated agent is detected" "$r"
cp "$port/dump-style-bold.md" "$work/boldp.bak"; echo x >> "$port/dump-style-bold.md"
python3 -I "$root/tools/build-specialists.py" --check >/dev/null 2>&1; rc=$?; cp "$work/boldp.bak" "$port/dump-style-bold.md"; if [ "$rc" != 0 ]; then r=0; else r=1; fi; check "negative: drift in a portable file is detected" "$r"

"$root/scripts/build-dist.sh" "$work/dist" >/dev/null 2>&1; check "the dist build succeeds" "$?"
mkdir -p "$work/z1" "$work/z2"; unzip -q "$work/dist/dump-this.zip" -d "$work/z1"; unzip -q "$work/dist/dump-this-openai.zip" -d "$work/z2"
if [ "$(ls "$work/z1/dump-this/specialists" | wc -l | tr -d ' ')" = 17 ] && [ "$(ls "$work/z2/skills/dump-this/specialists" | wc -l | tr -d ' ')" = 17 ]; then r=0; else r=1; fi; check "both ZIPs carry the 17 portable specialists" "$r"
if [ -z "$(find "$work/z1" "$work/z2" -name agents -o -name 'dump-art-director.md' -path '*agents*' | head -1)" ]; then r=0; else r=1; fi; check "native agents are not in the ZIPs, they come with the Claude Code plugin" "$r"
valid_all=0; for ex in "$root"/spec/art-direction/v1/examples/*.json; do python3 -I "$work/z1/dump-this/mixxed-feel/validate.py" "$ex" >/dev/null 2>&1 || valid_all=1; done; [ "$valid_all" = 0 ]; check "the validator inside the unzipped claude.ai ZIP validates the three contracts" "$?"
echo '{"schemaVersion":1}' > "$work/bad.json"; python3 -I "$work/z1/dump-this/mixxed-feel/validate.py" "$work/bad.json" >/dev/null 2>&1; [ "$?" != 0 ]; check "negative: the packaged validator rejects an invalid contract" "$?"
if [ -n "${CLAUDE_BIN:-}" ] && [ -x "${CLAUDE_BIN:-}" ]; then
  HOME="$work/h" CLAUDE_CONFIG_DIR="$work/cc" "$CLAUDE_BIN" plugin validate "$root" >/dev/null 2>&1; check "claude plugin validate accepts the plugin with its agents" "$?"
fi
echo "$ok ok, $bad failed"
[ "$bad" = 0 ]
