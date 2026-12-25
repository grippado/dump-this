#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
ok() { pass=$((pass + 1)); }
no() {
  fail=$((fail + 1))
  echo "FAIL: $1" >&2
}

check() {
  python3 -I - "$1" <<'PY'
import json
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
main = json.loads((root / "mcp/wrangler.jsonc").read_text(encoding="utf-8"))
debug = json.loads((root / "mcp/wrangler.debug.jsonc").read_text(encoding="utf-8"))
errors = []

for label, block in [("top", main), *main["env"].items()]:
    for key in ("route", "routes"):
        if key in block:
            errors.append(f"mcp/wrangler.jsonc {label} declares {key}")

host = "dump-this-mcp-debug.gripp.link"
if debug.get("routes") != [{"pattern": host, "custom_domain": True}] or "route" in debug or "env" in debug:
    errors.append("the debug file must route exactly one custom domain and have no environments")
for key in ("workers_dev", "preview_urls", "logpush"):
    if debug.get(key) is not False:
        errors.append(f"debug {key} must be false")
if debug.get("observability") != {"enabled": False}:
    errors.append("debug observability must be off")
if "limits" in debug:
    errors.append("debug must not set paid plan limits")
local = main["env"]["debug"]
taken = [main["name"], *(block["name"] for block in main["env"].values())]
if debug.get("name") != "dump-this-mcp-debug" or debug["name"] in taken:
    errors.append("the public debug Worker name must not be used by the main config")
if debug.get("ratelimits") != local["ratelimits"]:
    errors.append("debug rate limit differs from env.debug")
if debug.get("vars") != {**local["vars"], "EXPIRES_AT": ""}:
    errors.append("debug vars must be env.debug plus an empty EXPIRES_AT")
if debug.get("main") != main["main"] or debug.get("compatibility_date") != main["compatibility_date"]:
    errors.append("debug entry point or compatibility date differs")

deploys = re.compile(r"wrangler\b.*\b(deploy|publish|versions)\b|deploy-mcp-debug|wrangler-action|CLOUDFLARE_API|CF_API")


def commands(text):
    for line in text.replace("\\\n", " ").splitlines():
        yield from re.split(r"&&|\|\||;|\|", line)


sources = [(p.name, p.read_text(encoding="utf-8")) for p in sorted((root / ".github/workflows").glob("*.y*ml"))]
package = json.loads((root / "mcp/package.json").read_text(encoding="utf-8"))
sources += [(f"package script {name}", command) for name, command in package["scripts"].items()]
for label, text in sources:
    for command in commands(text):
        if deploys.search(command) and "--dry-run" not in command:
            errors.append(f"{label} deploys: {command.strip()}")
configs = sorted(p.relative_to(root).as_posix() for p in root.glob("**/wrangler*.*") if "node_modules" not in p.parts and ".wrangler" not in p.parts and ".worktrees" not in p.relative_to(root).parts)
if configs != ["mcp/wrangler.debug.jsonc", "mcp/wrangler.jsonc"]:
    errors.append(f"unexpected Wrangler config files: {configs}")

for error in errors:
    print(f"mcp-deploy: {error}", file=sys.stderr)
sys.exit(1 if errors else 0)
PY
}

fixture() {
  rm -rf "$WORK/repo"
  mkdir -p "$WORK/repo/mcp" "$WORK/repo/.github/workflows"
  cp "$ROOT/mcp/wrangler.jsonc" "$ROOT/mcp/wrangler.debug.jsonc" "$ROOT/mcp/package.json" "$WORK/repo/mcp/"
  cp "$ROOT"/.github/workflows/*.yml "$WORK/repo/.github/workflows/"
}

edit() {
  python3 -I - "$WORK/repo/$1" "$2" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
data = json.loads(path.read_text(encoding="utf-8"))
exec(sys.argv[2])
path.write_text(json.dumps(data), encoding="utf-8")
PY
}

refused() {
  if check "$WORK/repo" 2>/dev/null; then no "accepted: $1"; else ok; fi
}

if check "$ROOT"; then ok; else no "the repository does not pass"; fi
fixture
if check "$WORK/repo"; then ok; else no "the untouched copy does not pass"; fi

fixture && edit mcp/wrangler.jsonc 'data["env"]["debug"]["routes"]=[{"pattern":"x.gripp.link","custom_domain":True}]' && refused "route in the main config"
fixture && edit mcp/wrangler.debug.jsonc 'data["routes"]=[{"pattern":"*.gripp.link/*","zone_name":"gripp.link"}]' && refused "wildcard route"
fixture && edit mcp/wrangler.debug.jsonc 'data["workers_dev"]=True' && refused "workers_dev on"
fixture && edit mcp/wrangler.debug.jsonc 'data["observability"]={"enabled":True}' && refused "observability on"
fixture && edit mcp/wrangler.debug.jsonc 'data["vars"]["EXPIRES_AT"]="2999-01-01T00:00:00Z"' && refused "committed expiry"
fixture && edit mcp/wrangler.debug.jsonc 'data["name"]="dump-this-mcp-local"' && refused "shared Worker name"
fixture && edit mcp/wrangler.jsonc 'data["env"]["debug"]["name"]="dump-this-mcp-debug"' && refused "public Worker name in the main config"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="bash ../scripts/deploy-mcp-debug.sh"' && refused "script calling the deploy script"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="wrangler --config wrangler.debug.jsonc deploy"' && refused "config flag before deploy"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="wrangler deploy --dry-run && wrangler deploy"' && refused "dry run followed by a deploy"
fixture && printf '      - run: |\n          npx wrangler \\\n            deploy\n' >>"$WORK/repo/.github/workflows/ci.yml" && refused "continued line in a workflow"
fixture && cp "$WORK/repo/mcp/wrangler.debug.jsonc" "$WORK/repo/mcp/wrangler.other.jsonc" && refused "another Wrangler file"
fixture && edit mcp/wrangler.debug.jsonc 'del data["ratelimits"]' && refused "no rate limit"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="wrangler deploy --config wrangler.debug.jsonc"' && refused "deploy in a package script"
fixture && printf '      - run: bash scripts/deploy-mcp-debug.sh\n' >>"$WORK/repo/.github/workflows/ci.yml" && refused "deploy in a workflow"

mkdir -p "$WORK/bin"
printf '#!/usr/bin/env bash\necho "REACHED WRANGLER $*"\n' >"$WORK/bin/pnpm"
chmod +x "$WORK/bin/pnpm"

deploy() {
  env -u CI -u CONFIRM_DEBUG_DEPLOY PATH="$WORK/bin:$PATH" "$@" 2>&1
}

says() {
  local want=$1 out
  shift
  if out=$(deploy "$@"); then
    no "ran instead of refusing: $want"
  elif [[ "$out" == *"$want"* ]]; then
    ok
  else
    no "expected '$want', got: $out"
  fi
}

S="$ROOT/scripts/deploy-mcp-debug.sh"
says "set CONFIRM_DEBUG_DEPLOY" bash "$S"
says "never runs in CI" CI=true bash "$S"
says "between 1 and 14" bash "$S" --days 15
says "between 1 and 14" bash "$S" --days 0
says "usage" bash "$S" --yes

git init -q --bare "$WORK/origin.git"
git init -q -b main "$WORK/clone"
mkdir -p "$WORK/clone/scripts" "$WORK/clone/mcp"
cp "$S" "$WORK/clone/scripts/"
touch "$WORK/clone/mcp/keep"
commit() {
  git -C "$WORK/clone" add -A
  git -C "$WORK/clone" -c user.name=gate -c user.email=gate@localhost -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m "$1"
}
commit base
git -C "$WORK/clone" remote add origin "$WORK/origin.git"
git -C "$WORK/clone" push -q origin main

C="$WORK/clone/scripts/deploy-mcp-debug.sh"
YES=CONFIRM_DEBUG_DEPLOY=dump-this-mcp-debug.gripp.link
out=$(deploy "$YES" bash "$C") || true
if [[ "$out" == *"REACHED WRANGLER exec wrangler deploy --config wrangler.debug.jsonc --var SOURCE_COMMIT:"*"--var EXPIRES_AT:"* ]]; then
  ok
else
  no "a clean commit on main did not reach wrangler: $out"
fi
touch "$WORK/clone/dirty"
says "working tree has changes" "$YES" bash "$C"
commit ahead
says "HEAD is not on origin/main" "$YES" bash "$C"

contains() {
  unzip -p "$1" >"$WORK/content" || return 2
  grep -q "mcp-debug" "$WORK/content"
}

if bash "$ROOT/scripts/build-dist.sh" "$WORK/dist" >/dev/null; then
  for archive in "$WORK"/dist/*.zip; do
    status=0
    contains "$archive" || status=$?
    if [ "$status" -eq 1 ]; then ok; else no "$(basename "$archive") names the debug address or cannot be read"; fi
    cp "$archive" "$WORK/tainted.zip"
    python3 -I -c 'import sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z: items=[(n,z.read(n)) for n in z.namelist()]
with zipfile.ZipFile(sys.argv[1],"w") as z:
    z.writestr("0-first.txt","dump-this-mcp-debug")
    for n,b in items: z.writestr(n,b)' "$WORK/tainted.zip"
    if contains "$WORK/tainted.zip"; then ok; else no "a tainted $(basename "$archive") was not caught"; fi
  done
else
  no "the dist build failed"
fi

echo "mcp-deploy gate: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
