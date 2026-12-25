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
production = json.loads((root / "mcp/wrangler.production.jsonc").read_text(encoding="utf-8"))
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

prod_host = "dump-this-mcp.gripp.link"
if production.get("routes") != [{"pattern": prod_host, "custom_domain": True}] or "route" in production or "env" in production:
    errors.append("the production file must route exactly one custom domain and have no environments")
for key in ("workers_dev", "preview_urls", "logpush"):
    if production.get(key) is not False:
        errors.append(f"production {key} must be false")
if production.get("observability") != {"enabled": False}:
    errors.append("production observability must be off")
if "limits" in production:
    errors.append("production must not set paid plan limits")
if production.get("name") != "dump-this-mcp" or production["name"] in [*taken, debug.get("name")]:
    errors.append("the production Worker name must be used by the production file only")
limiter = [{"name": "LIMITER", "namespace_id": "526002", "simple": {"limit": 600, "period": 60}}]
if production.get("ratelimits") != limiter or "526002" in json.dumps([main, debug]):
    errors.append("production needs its own rate limit of 600 per minute")
if production.get("vars") != {"ALLOWED_ORIGINS": "", "SOURCE_COMMIT": "", "REQUIRE_SOURCE_COMMIT": "1"}:
    errors.append("production vars must be closed origins, an empty commit and the commit requirement")
if production.get("main") != main["main"] or production.get("compatibility_date") != main["compatibility_date"]:
    errors.append("production entry point or compatibility date differs")

deploys = re.compile(r"wrangler\b.*\b(deploy|publish|versions)\b|deploy-mcp-(debug|production)|wrangler-action|CLOUDFLARE_API|CF_API")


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
if configs != ["mcp/wrangler.debug.jsonc", "mcp/wrangler.jsonc", "mcp/wrangler.production.jsonc"]:
    errors.append(f"unexpected Wrangler config files: {configs}")

for error in errors:
    print(f"mcp-deploy: {error}", file=sys.stderr)
sys.exit(1 if errors else 0)
PY
}

fixture() {
  rm -rf "$WORK/repo"
  mkdir -p "$WORK/repo/mcp" "$WORK/repo/.github/workflows"
  cp "$ROOT/mcp/wrangler.jsonc" "$ROOT/mcp/wrangler.debug.jsonc" "$ROOT/mcp/wrangler.production.jsonc" "$ROOT/mcp/package.json" "$WORK/repo/mcp/"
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

P=mcp/wrangler.production.jsonc
fixture && edit $P 'data["vars"]["EXPIRES_AT"]=""' && refused "expiry key in production"
fixture && edit $P 'data["routes"]=[{"pattern":"*.gripp.link/*","zone_name":"gripp.link"}]' && refused "wildcard route in production"
fixture && edit $P 'data["routes"].append({"pattern":"mcp.gripp.link","custom_domain":True})' && refused "extra production route"
fixture && edit $P 'data["env"]={"x":{}}' && refused "environment in the production file"
fixture && edit $P 'data["workers_dev"]=True' && refused "production workers_dev on"
fixture && edit $P 'data["preview_urls"]=True' && refused "production previews on"
fixture && edit $P 'data["logpush"]=True' && refused "production logpush on"
fixture && edit $P 'data["observability"]={"enabled":True}' && refused "production observability on"
fixture && edit $P 'data["limits"]={"cpu_ms":50}' && refused "production paid limits"
fixture && edit $P 'del data["ratelimits"]' && refused "no production rate limit"
fixture && edit $P 'data["ratelimits"][0]["namespace_id"]="526001"' && refused "namespace shared with debug"
fixture && edit $P 'del data["vars"]["REQUIRE_SOURCE_COMMIT"]' && refused "commit not required"
fixture && edit mcp/wrangler.jsonc 'data["env"]["production"]={"name":"dump-this-mcp"}' && refused "production Worker name in the main config"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="bash ../scripts/deploy-mcp-production.sh"' && refused "script calling the production deploy"
fixture && printf '      - run: bash scripts/deploy-mcp-production.sh\n' >>"$WORK/repo/.github/workflows/ci.yml" && refused "production deploy in a workflow"

mkdir -p "$WORK/bin"
printf '#!/usr/bin/env bash\necho "REACHED WRANGLER $*"\n' >"$WORK/bin/pnpm"
chmod +x "$WORK/bin/pnpm"

deploy() {
  env -u CI -u CONFIRM_DEBUG_DEPLOY -u CONFIRM_PRODUCTION_DEPLOY PATH="$WORK/bin:$PATH" "$@" 2>&1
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

PS="$ROOT/scripts/deploy-mcp-production.sh"
PYES=CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp.gripp.link
says "set CONFIRM_PRODUCTION_DEPLOY" bash "$PS"
says "set CONFIRM_PRODUCTION_DEPLOY" CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp-debug.gripp.link bash "$PS"
says "never runs in CI" CI=true "$PYES" bash "$PS"
says "usage" bash "$PS" --yes
says "run it in a terminal" "$PYES" bash "$PS" </dev/null

terminal() {
  deploy "$@" </dev/null >/dev/null 2>&1 || true
  env -u CI -u CONFIRM_DEBUG_DEPLOY PATH="$WORK/bin:$PATH" "${@:1:$#-2}" python3 -I -c 'import os,pty,sys
status = pty.spawn(sys.argv[1:])
sys.exit(os.waitstatus_to_exitcode(status))' "${@: -2}" </dev/null 2>&1
}

git -C "$WORK/clone" reset -q --hard origin/main
git -C "$WORK/clone" clean -qfd
cp "$PS" "$WORK/clone/scripts/"
commit production
git -C "$WORK/clone" push -q origin main
PC="$WORK/clone/scripts/deploy-mcp-production.sh"
reached="REACHED WRANGLER exec wrangler deploy --config wrangler.production.jsonc --var SOURCE_COMMIT:"
out=$(terminal "$PYES" bash "$PC") || true
if [[ "$out" == *"REACHED WRANGLER install --frozen-lockfile"*"$reached"* && "$out" != *"rollback"* && "$out" != *"EXPIRES_AT"* ]]; then
  ok
else
  no "a clean tip of main did not reach the production deploy: $out"
fi
git -C "$WORK/clone" checkout -q HEAD~1
git -C "$WORK/clone" checkout -q main -- scripts/deploy-mcp-production.sh
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"working tree has changes"* ]] && ok || no "a dirty tree was not refused in a terminal: $out"
git -C "$WORK/clone" reset -q --hard
git -C "$WORK/clone" checkout -q main
touch "$WORK/clone/later"
commit later
git -C "$WORK/clone" push -q origin main
git -C "$WORK/clone" checkout -q HEAD~1
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"this is a rollback"*"$reached"* ]] && ok || no "an older main commit was not accepted as a rollback: $out"
git -C "$WORK/clone" checkout -q main
touch "$WORK/clone/unpushed"
commit unpushed
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"HEAD is not on origin/main"* && "$out" != *"REACHED"* ]] && ok || no "an unpushed commit was not refused: $out"

watch() {
  python3 -I - "$WORK/watch.json" "$@" <<'PY'
import json
import sys

status, p99, requests, today, edge = sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
worker = [{"dimensions": {"status": status}, "sum": {"requests": requests, "errors": 0}, "quantiles": {"cpuTimeP50": 500, "cpuTimeP99": p99}}] if requests else []
account = {"data": {"viewer": {"accounts": [{"worker": worker, "account": [{"dimensions": {"scriptName": "x"}, "sum": {"requests": today}}]}]}}}
zone = {"data": {"viewer": {"zones": [{"edge": [{"count": 3, "dimensions": {"edgeResponseStatus": edge}}]}]}}}
json.dump({"account": account, "zone": zone}, open(sys.argv[1], "w"))
PY
}

watched() {
  local want=$1 text=$2 out status=0
  shift 2
  watch "$@"
  out=$(python3 -I "$ROOT/scripts/mcp-production-watch.py" --fixture "$WORK/watch.json" 2>&1) || status=$?
  if [ "$status" -eq "$want" ] && [[ "$out" == *"$text"* ]]; then ok; else no "watch $*: exit $status, $out"; fi
}

watched 0 "within thresholds" success 10000 500 50000 200
watched 2 "CPU P99" success 10001 500 100 200
watched 2 "close to the maximum" success 20000 12 100 200
watched 2 "exceeded resources" exceededResources 100 1 100 200
watched 2 "account requests" success 100 500 50001 200
watched 0 "answers were 429" success 100 500 100 429
watched 0 "answers were 5xx" success 100 500 100 503
watched 3 "no invocation" success 0 0 100 200
echo '{"account":{"errors":[{"message":"denied"}]},"zone":{}}' >"$WORK/watch.json"
status=0
python3 -I "$ROOT/scripts/mcp-production-watch.py" --fixture "$WORK/watch.json" >/dev/null || status=$?
if [ "$status" -eq 3 ]; then ok; else no "an API error was not reported as unknown: $status"; fi
status=0
env -u CLOUDFLARE_API_TOKEN python3 -I "$ROOT/scripts/mcp-production-watch.py" >/dev/null || status=$?
if [ "$status" -eq 3 ]; then ok; else no "a missing token was not reported as unknown: $status"; fi

contains() {
  unzip -p "$1" >"$WORK/content" || return 2
  grep -q -e "mcp-debug" -e "dump-this-mcp\.gripp" "$WORK/content"
}

if bash "$ROOT/scripts/build-dist.sh" "$WORK/dist" >/dev/null; then
  for archive in "$WORK"/dist/*.zip; do
    status=0
    contains "$archive" || status=$?
    if [ "$status" -eq 1 ]; then ok; else no "$(basename "$archive") names a server address or cannot be read"; fi
    cp "$archive" "$WORK/tainted.zip"
    python3 -I -c 'import sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z: items=[(n,z.read(n)) for n in z.namelist()]
with zipfile.ZipFile(sys.argv[1],"w") as z:
    z.writestr("0-first.txt","dump-this-mcp-debug")
    for n,b in items: z.writestr(n,b)' "$WORK/tainted.zip"
    if contains "$WORK/tainted.zip"; then ok; else no "a tainted $(basename "$archive") was not caught"; fi
    cp "$archive" "$WORK/tainted.zip"
    python3 -I -c 'import sys,zipfile
with zipfile.ZipFile(sys.argv[1],"a") as z: z.writestr("z.txt","https://dump-this-mcp.gripp.link/mcp")' "$WORK/tainted.zip"
    if contains "$WORK/tainted.zip"; then ok; else no "the production address in $(basename "$archive") was not caught"; fi
  done
else
  no "the dist build failed"
fi

echo "mcp-deploy gate: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
