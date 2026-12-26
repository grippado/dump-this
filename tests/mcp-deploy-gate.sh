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
paid = json.loads((root / "mcp/wrangler.production.paid.jsonc").read_text(encoding="utf-8"))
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

if paid != {**production, "limits": {"cpu_ms": 100}}:
    errors.append("the paid file must be the production file plus limits.cpu_ms 100, nothing else")

deploys = re.compile(r"wrangler\b.*\b(deploy|publish|versions|delete|rollback|secret)\b|deploy-mcp-(debug|production)|wrangler-action|CLOUDFLARE_API|CF_API")


def commands(text):
    for line in text.replace("\\\n", " ").splitlines():
        yield from re.split(r"&&|\|\||;|\|", line)


sources = [(p.name, p.read_text(encoding="utf-8")) for p in sorted((root / ".github/workflows").glob("*.y*ml"))]
package = json.loads((root / "mcp/package.json").read_text(encoding="utf-8"))
sources += [(f"package script {name}", command) for name, command in package["scripts"].items()]
for name, text in sources:
    if name.endswith((".yml", ".yaml")) and re.search(r"\bwrangler\b", text):
        errors.append(f"{name} mentions wrangler")
for label, text in sources:
    for command in commands(text):
        if deploys.search(command) and "--dry-run" not in command:
            errors.append(f"{label} deploys: {command.strip()}")
configs = sorted(p.relative_to(root).as_posix() for p in root.glob("**/wrangler*.*") if "node_modules" not in p.parts and ".wrangler" not in p.parts and ".worktrees" not in p.relative_to(root).parts)
if configs != ["mcp/wrangler.debug.jsonc", "mcp/wrangler.jsonc", "mcp/wrangler.production.jsonc", "mcp/wrangler.production.paid.jsonc"]:
    errors.append(f"unexpected Wrangler config files: {configs}")

for error in errors:
    print(f"mcp-deploy: {error}", file=sys.stderr)
sys.exit(1 if errors else 0)
PY
}

fixture() {
  rm -rf "$WORK/repo"
  mkdir -p "$WORK/repo/mcp" "$WORK/repo/.github/workflows"
  cp "$ROOT/mcp/wrangler.jsonc" "$ROOT/mcp/wrangler.debug.jsonc" "$ROOT/mcp/wrangler.production.jsonc" "$ROOT/mcp/wrangler.production.paid.jsonc" "$ROOT/mcp/package.json" "$WORK/repo/mcp/"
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

fixture; if edit mcp/wrangler.jsonc 'data["env"]["debug"]["routes"]=[{"pattern":"x.gripp.link","custom_domain":True}]'; then refused "route in the main config"; else no 'broken mutation: '"route in the main config"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'data["routes"]=[{"pattern":"*.gripp.link/*","zone_name":"gripp.link"}]'; then refused "wildcard route"; else no 'broken mutation: '"wildcard route"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'data["workers_dev"]=True'; then refused "workers_dev on"; else no 'broken mutation: '"workers_dev on"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'data["observability"]={"enabled":True}'; then refused "observability on"; else no 'broken mutation: '"observability on"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'data["vars"]["EXPIRES_AT"]="2999-01-01T00:00:00Z"'; then refused "committed expiry"; else no 'broken mutation: '"committed expiry"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'data["name"]="dump-this-mcp-local"'; then refused "shared Worker name"; else no 'broken mutation: '"shared Worker name"; fi
fixture; if edit mcp/wrangler.jsonc 'data["env"]["debug"]["name"]="dump-this-mcp-debug"'; then refused "public Worker name in the main config"; else no 'broken mutation: '"public Worker name in the main config"; fi
fixture; if edit mcp/package.json 'data["scripts"]["ship"]="bash ../scripts/deploy-mcp-debug.sh"'; then refused "script calling the deploy script"; else no 'broken mutation: '"script calling the deploy script"; fi
fixture; if edit mcp/package.json 'data["scripts"]["ship"]="wrangler --config wrangler.debug.jsonc deploy"'; then refused "config flag before deploy"; else no 'broken mutation: '"config flag before deploy"; fi
fixture; if edit mcp/package.json 'data["scripts"]["ship"]="wrangler deploy --dry-run && wrangler deploy"'; then refused "dry run followed by a deploy"; else no 'broken mutation: '"dry run followed by a deploy"; fi
fixture; if printf '      - run: |\n          npx wrangler \\\n            deploy\n' >>"$WORK/repo/.github/workflows/ci.yml"; then refused "continued line in a workflow"; else no 'broken mutation: '"continued line in a workflow"; fi
fixture; if cp "$WORK/repo/mcp/wrangler.debug.jsonc" "$WORK/repo/mcp/wrangler.other.jsonc"; then refused "another Wrangler file"; else no 'broken mutation: '"another Wrangler file"; fi
fixture; if edit mcp/wrangler.debug.jsonc 'del data["ratelimits"]'; then refused "no rate limit"; else no 'broken mutation: '"no rate limit"; fi
fixture; if edit mcp/package.json 'data["scripts"]["ship"]="wrangler deploy --config wrangler.debug.jsonc"'; then refused "deploy in a package script"; else no 'broken mutation: '"deploy in a package script"; fi
fixture; if printf '      - run: bash scripts/deploy-mcp-debug.sh\n' >>"$WORK/repo/.github/workflows/ci.yml"; then refused "deploy in a workflow"; else no 'broken mutation: '"deploy in a workflow"; fi

P=mcp/wrangler.production.jsonc
fixture; if edit $P 'data["vars"]["EXPIRES_AT"]=""'; then refused "expiry key in production"; else no 'broken mutation: '"expiry key in production"; fi
fixture; if edit $P 'data["routes"]=[{"pattern":"*.gripp.link/*","zone_name":"gripp.link"}]'; then refused "wildcard route in production"; else no 'broken mutation: '"wildcard route in production"; fi
fixture; if edit $P 'data["routes"].append({"pattern":"mcp.gripp.link","custom_domain":True})'; then refused "extra production route"; else no 'broken mutation: '"extra production route"; fi
fixture; if edit $P 'data["env"]={"x":{}}'; then refused "environment in the production file"; else no 'broken mutation: '"environment in the production file"; fi
fixture; if edit $P 'data["workers_dev"]=True'; then refused "production workers_dev on"; else no 'broken mutation: '"production workers_dev on"; fi
fixture; if edit $P 'data["preview_urls"]=True'; then refused "production previews on"; else no 'broken mutation: '"production previews on"; fi
fixture; if edit $P 'data["logpush"]=True'; then refused "production logpush on"; else no 'broken mutation: '"production logpush on"; fi
fixture; if edit $P 'data["observability"]={"enabled":True}'; then refused "production observability on"; else no 'broken mutation: '"production observability on"; fi
fixture; if edit $P 'data["limits"]={"cpu_ms":50}'; then refused "production paid limits"; else no 'broken mutation: '"production paid limits"; fi
fixture; if edit $P 'del data["ratelimits"]'; then refused "no production rate limit"; else no 'broken mutation: '"no production rate limit"; fi
fixture; if edit $P 'data["ratelimits"][0]["namespace_id"]="526001"'; then refused "namespace shared with debug"; else no 'broken mutation: '"namespace shared with debug"; fi
fixture; if edit $P 'del data["vars"]["REQUIRE_SOURCE_COMMIT"]'; then refused "commit not required"; else no 'broken mutation: '"commit not required"; fi
fixture; if edit mcp/wrangler.jsonc 'data["env"]["production"]={"name":"dump-this-mcp"}'; then refused "production Worker name in the main config"; else no 'broken mutation: '"production Worker name in the main config"; fi
fixture; if edit mcp/package.json 'data["scripts"]["ship"]="bash ../scripts/deploy-mcp-production.sh"'; then refused "script calling the production deploy"; else no 'broken mutation: '"script calling the production deploy"; fi
fixture; if printf '      - run: bash scripts/deploy-mcp-production.sh\n' >>"$WORK/repo/.github/workflows/ci.yml"; then refused "production deploy in a workflow"; else no 'broken mutation: '"production deploy in a workflow"; fi

Q=mcp/wrangler.production.paid.jsonc
fixture; if edit $Q 'del data["limits"]'; then refused "paid file without a CPU limit"; else no "broken mutation: paid without limit"; fi
fixture; if edit $Q 'data["limits"]["cpu_ms"]=30000'; then refused "paid CPU limit raised"; else no "broken mutation: paid limit raised"; fi
fixture; if edit $Q 'data["observability"]={"enabled":True}'; then refused "observability on in the paid file"; else no "broken mutation: paid observability"; fi
fixture; if edit $Q 'data["name"]="other"'; then refused "another name in the paid file"; else no "broken mutation: paid name"; fi

for sub in "secret put X" rollback delete; do
  fixture
  if edit mcp/package.json "data['scripts']['ship']='wrangler $sub --config wrangler.production.jsonc'"; then refused "package script running $sub"; else no "broken mutation: $sub"; fi
done
fixture; if printf '      - run: >\n          npx wrangler\n          deploy\n' >>"$WORK/repo/.github/workflows/ci.yml"; then refused "folded workflow command"; else no "broken mutation: folded"; fi

mkdir -p "$WORK/bin"
printf '#!/usr/bin/env bash\necho "REACHED WRANGLER $* |CI=${CI-unset} ENV=${CLOUDFLARE_ENV-unset} NAME=${WRANGLER_CI_OVERRIDE_NAME-unset} KEY=${CLOUDFLARE_API_KEY-unset} TOKEN=${CLOUDFLARE_API_TOKEN-unset}|"\n' >"$WORK/bin/pnpm"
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
says "free or paid" bash "$PS" --plan pro
says "free or paid" bash "$PS" --plan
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
printf 'import os, sys\nprint("PREFLIGHT RAN " + " ".join(sys.argv[1:]))\nsys.exit(int(os.environ.get("STUB_PREFLIGHT", "0")))\n' >"$WORK/clone/scripts/mcp-production-preflight.py"
commit production
git -C "$WORK/clone" push -q origin main
PC="$WORK/clone/scripts/deploy-mcp-production.sh"
reached="REACHED WRANGLER exec wrangler deploy --config wrangler.production.jsonc --env  --var SOURCE_COMMIT:"
piped() {
  env -u CI -u CONFIRM_DEBUG_DEPLOY PATH="$WORK/bin:$PATH" "$PYES" python3 -I -c 'import os,pty,sys
status = pty.spawn(["bash", "-c", sys.argv[1], "sh", sys.argv[2]])
sys.exit(os.waitstatus_to_exitcode(status))' "$1" "$PC" </dev/null 2>&1
}

tip=$(git -C "$WORK/clone" rev-parse HEAD)
out=$(terminal BUILD_NUMBER=1 CLOUDFLARE_ENV=staging WRANGLER_CI_OVERRIDE_NAME=other CLOUDFLARE_API_KEY=k CLOUDFLARE_API_TOKEN=t "$PYES" bash "$PC") || true
if [[ "$out" == *"REACHED WRANGLER install --frozen-lockfile"*"${reached}${tip} |CI=false ENV=unset NAME=unset KEY=unset TOKEN=t|"* ]]; then
  ok
else
  no "a clean tip of main did not reach the production deploy with its own commit and environment: $out"
fi
[[ "$out" == *"REACHED WRANGLER install"*"PREFLIGHT RAN --plan free"*"$reached"* ]] && ok || no "the preflight did not run right before the deploy: $out"
out=$(piped 'bash "$1" --plan paid') || true
[[ "$out" == *"PREFLIGHT RAN --plan paid"*"REACHED WRANGLER exec wrangler deploy --config wrangler.production.paid.jsonc --env  --var SOURCE_COMMIT:${tip}"* ]] && ok || no "the paid plan did not deploy the paid file: $out"
out=$(terminal STUB_PREFLIGHT=1 "$PYES" bash "$PC") || true
[[ "$out" == *"nothing was deployed"* && "$out" != *"$reached"* ]] && ok || no "a refused preflight still deployed: $out"
for redirect in 'bash "$1" </dev/null' 'bash "$1" | cat'; do
  out=$(piped "$redirect") || true
  [[ "$out" == *"run it in a terminal"* && "$out" != *"REACHED"* ]] && ok || no "ran without a full terminal ($redirect): $out"
done
echo 'mcp/.env' >>"$WORK/clone/.git/info/exclude"
echo 'CLOUDFLARE_ENV=x' >"$WORK/clone/mcp/.env"
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"Wrangler would load .env"* && "$out" != *"REACHED"* ]] && ok || no "an ignored .env file was not refused: $out"
rm "$WORK/clone/mcp/.env"
echo untracked >"$WORK/clone/stray"
git -C "$WORK/clone" config status.showUntrackedFiles no
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"working tree has changes"* ]] && ok || no "an untracked file was not refused in a terminal: $out"
git -C "$WORK/clone" config --unset status.showUntrackedFiles
rm "$WORK/clone/stray"

git clone -q "$WORK/origin.git" "$WORK/other" 2>/dev/null
git -C "$WORK/other" checkout -q main
touch "$WORK/other/later"
git -C "$WORK/other" add -A
git -C "$WORK/other" -c user.name=gate -c user.email=gate@localhost -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -q -m later
git -C "$WORK/other" push -q origin main
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"pass --rollback"* && "$out" != *"REACHED"* ]] && ok || no "a stale checkout was not refused: $out"
out=$(piped 'bash "$1" --rollback') || true
[[ "$out" == *"${reached}${tip}"* ]] && ok || no "an explicit rollback did not deploy the older commit: $out"
git -C "$WORK/clone" pull -q origin main
touch "$WORK/clone/unpushed"
commit unpushed
out=$(terminal "$PYES" bash "$PC") || true
[[ "$out" == *"HEAD is not on origin/main"* && "$out" != *"REACHED"* ]] && ok || no "an unpushed commit was not refused: $out"

watched() {
  local want=$1 text=$2 change=$3 out status=0
  python3 -I - "$WORK/watch.json" "$change" <<'PY'
import json
import sys

worker = [{"dimensions": {"status": "success"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 500, "errors": 0}, "quantiles": {"cpuTimeP50": 500, "cpuTimeP99": 10000}}]
def day(date, script, requests, interval=1):
    return {"dimensions": {"date": date, "scriptName": script}, "avg": {"sampleInterval": interval}, "sum": {"requests": requests}}
totals = [day("2030-01-01", "dump-this-mcp", 50000)]
pages = []
edge = [{"count": 500, "dimensions": {"edgeResponseStatus": 200}}]
zone = None
exec(sys.argv[2])
account = {"data": {"viewer": {"accounts": [{"worker": worker, "account": totals, "pages": pages}]}}}
json.dump({"account": account, "zone": zone or {"data": {"viewer": {"zones": [{"edge": edge}]}}}}, open(sys.argv[1], "w"))
PY
  out=$(python3 -I "$ROOT/scripts/mcp-production-watch.py" --fixture "$WORK/watch.json" 2>&1) || status=$?
  if [ "$status" -eq "$want" ] && [[ "$out" == *"$text"* ]]; then ok; else no "watch $change: exit $status, $out"; fi
}

watched 0 "within thresholds" 'pass'
watched 2 "CPU P99" 'worker[0]["quantiles"]["cpuTimeP99"] = 10001'
watched 2 "CPU P99" 'worker.append({"dimensions": {"status": "clientDisconnected"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 1, "errors": 0}, "quantiles": {"cpuTimeP50": 1, "cpuTimeP99": 20000}})'
watched 2 "close to the maximum" 'worker[0]["quantiles"]["cpuTimeP99"] = 20000; worker[0]["sum"]["requests"] = 12'
watched 2 "exceeded resources" 'worker[0]["dimensions"]["status"] = "exceededResources"'
watched 2 "the Worker is failing" 'worker[0]["dimensions"]["status"] = "scriptThrewException"'
watched 2 "the Worker is failing" 'worker[0]["sum"]["errors"] = 1'
watched 2 "account requests" 'totals[0]["sum"]["requests"] = 50001'
watched 2 "account requests" 'pages.append(day("2030-01-01", "a-site", 1))'
watched 2 "account requests" 'totals.append(day("2030-01-02", "dump-this-mcp", 60000)); totals[0]["sum"]["requests"] = 600'
watched 0 "within thresholds" 'totals.append(day("2030-01-02", "other", 40000)); totals[0]["sum"]["requests"] = 40000'
watched 0 "within thresholds" 'edge[0]["count"] = 600'
watched 0 "within thresholds" 'totals[0] = day("2030-01-01", "dump-this-mcp", 40000, 2)'
watched 3 "sampled estimate" 'totals[0] = day("2030-01-01", "dump-this-mcp", 40001, 2)'
watched 3 "601 edge answers" 'edge[0]["count"] = 601'
watched 3 "1 edge answers" 'edge[0]["count"] = 1'
watched 3 "row limit" 'totals.extend(day("2030-01-01", "s%d" % i, 0) for i in range(999))'
watched 3 "row limit" 'pages.extend(day("2030-01-01", "s%d" % i, 0) for i in range(1000))'
watched 2 "account requests" 'totals[0]["sum"]["requests"] = 50001; pages.extend(day("2030-01-01", "s%d" % i, 0) for i in range(1000))'
watched 2 "account requests" 'totals[0]["sum"]["requests"] = 50001; zone = {"errors": [{"message": "denied"}]}'
watched 3 "could not be read" 'zone = {"errors": [{"message": "denied"}]}'
watched 4 "not a pass" 'edge.append({"count": 3, "dimensions": {"edgeResponseStatus": 429}})'
watched 4 "not a pass" 'edge.append({"count": 3, "dimensions": {"edgeResponseStatus": 503}})'
watched 3 "no invocation" 'worker.clear()'
watched 3 "no edge answer" 'edge.clear()'
watched 3 "do not cover" 'totals.clear()'
watched 3 "do not cover" 'totals[0]["sum"]["requests"] = 5'
watched 2 "exceeded resources" 'worker[0]["dimensions"]["status"] = "exceededResources"; edge.clear()'
watched 2 "account requests" 'worker.clear(); totals[0]["sum"]["requests"] = 100000'
watched 3 "invocations of the Worker are sampled" 'worker[0]["avg"]["sampleInterval"] = 2'
watched 2 "exceeded resources" 'worker[0]["avg"]["sampleInterval"] = 100; worker[0]["dimensions"]["status"] = "exceededResources"'
if python3 -I - "$ROOT/scripts/mcp-production-watch.py" <<'PY'
import runpy
import sys
import urllib.error

module = runpy.run_path(sys.argv[1])


def ask(token, text, variables):
    if text == module["ZONE_QUERY"]:
        raise urllib.error.URLError("down")
    worker = [{"dimensions": {"status": "exceededResources"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 50, "errors": 0}, "quantiles": {"cpuTimeP99": 1}}]
    return {"data": {"viewer": {"accounts": [{"worker": worker, "account": [], "pages": []}]}}}


account, zone = module["fetch"](ask, "t", {}, {})
stops, _ = module["judge"](account, zone, "dump-this-mcp")
assert stops == ["exceeded resources"], stops
PY
then ok; else no "a failed zone query hid a proven stop"; fi
if python3 -I - "$ROOT/scripts/mcp-production-watch.py" <<'PY'
import datetime
import runpy
import sys

window = runpy.run_path(sys.argv[1])["window"]
now = datetime.datetime(2030, 1, 2, 3, 0, tzinfo=datetime.timezone.utc)
assert window("2030-01-01T20:00:00Z", now) == ("2030-01-01T20:00:00Z", "2030-01-01T00:00:00Z", "2030-01-02T03:00:00Z")
assert window(None, now)[:2] == ("2030-01-01T03:00:00Z", "2030-01-01T00:00:00Z")
PY
then ok; else no "the daily totals do not start at the day of --since"; fi
echo '{"account":{"errors":[{"message":"denied"}]},"zone":{}}' >"$WORK/watch.json"
status=0
python3 -I "$ROOT/scripts/mcp-production-watch.py" --fixture "$WORK/watch.json" >/dev/null || status=$?
if [ "$status" -eq 3 ]; then ok; else no "an API error was not reported as unknown: $status"; fi
status=0
env -u CLOUDFLARE_API_TOKEN python3 -I "$ROOT/scripts/mcp-production-watch.py" >/dev/null || status=$?
if [ "$status" -eq 3 ]; then ok; else no "a missing token was not reported as unknown: $status"; fi

paid_watch() {
  local want=$1 text=$2 change=$3 out status=0
  python3 -I - "$WORK/paid.json" "$change" <<'PY'
import json
import sys

def day(date, script, requests, interval=1):
    return {"dimensions": {"date": date, "scriptName": script}, "avg": {"sampleInterval": interval}, "sum": {"requests": requests}}
def month(script, requests, cpu_us, interval=1):
    return {"dimensions": {"date": "2029-12-20", "scriptName": script}, "avg": {"sampleInterval": interval}, "sum": {"requests": requests, "cpuTimeUs": cpu_us}}
def limits():
    return {"enabled": True, "maxDuration": 2764800, "maxPageSize": 10000, "notOlderThan": 7776000}
settings = {"workersInvocationsAdaptive": limits(), "pagesFunctionsInvocationsAdaptiveGroups": limits()}
worker = [{"dimensions": {"status": "success"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 500, "errors": 0}, "quantiles": {"cpuTimeP50": 500, "cpuTimeP99": 50000}}]
totals = [day("2030-01-01", "dump-this-mcp", 300000)]
cycle = [month("dump-this-mcp", 8000000, 24000000000)]
quiet = False
cycle_pages = []
cycle_answer = None
exec(sys.argv[2])
account = {"data": {"viewer": {"accounts": [{"worker": worker, "account": totals, "pages": []}]}}}
zone = {"data": {"viewer": {"zones": [{"edge": [{"count": 500, "dimensions": {"edgeResponseStatus": 200}}]}]}}}
cycle_answer = cycle_answer or {"data": {"viewer": {"accounts": [{"settings": settings, "cycle": cycle, "cyclePages": cycle_pages}]}}}
json.dump({"account": account, "zone": zone, "cycle": cycle_answer}, open(sys.argv[1], "w"))
PY
  out=$(python3 -I "$ROOT/scripts/mcp-production-watch.py" --plan paid --fixture "$WORK/paid.json" 2>&1) || status=$?
  if [ "$status" -eq "$want" ] && [[ "$out" == *"$text"* ]]; then ok; else no "paid watch $change: exit $status, $out"; fi
}

paid_watch 0 "within thresholds" 'pass'
paid_watch 2 "CPU P99" 'worker[0]["quantiles"]["cpuTimeP99"] = 50001'
paid_watch 2 "exceeded resources" 'worker[0]["dimensions"]["status"] = "exceededResources"'
paid_watch 2 "the Worker is failing" 'worker[0]["sum"]["errors"] = 1'
paid_watch 2 "account requests" 'totals[0]["sum"]["requests"] = 300001'
paid_watch 2 "billing period requests" 'cycle[0]["sum"]["requests"] = 8000001'
paid_watch 2 "billing period CPU" 'cycle[0]["sum"]["cpuTimeUs"] = 24000001000'
paid_watch 3 "could not be read" 'cycle_answer = {"errors": [{"message": "denied"}]}'
paid_watch 3 "could not be read" 'del cycle[0]["sum"]["cpuTimeUs"]'
paid_watch 3 "do not cover" 'cycle.clear()'
paid_watch 3 "do not cover" 'cycle[0] = month("dump-this-mcp", 269999, 1000)'
paid_watch 3 "do not cover" 'cycle[0] = month("other", 300000, 1000)'
paid_watch 0 "within thresholds" 'cycle[0] = month("dump-this-mcp", 270000, 1000)'
paid_watch 0 "first day with rows in the 31 day query: 2029-12-20" 'pass'
for name in workersInvocationsAdaptive pagesFunctionsInvocationsAdaptiveGroups; do
  paid_watch 3 "does not serve" "settings['$name']['notOlderThan'] = 2678399"
  paid_watch 3 "does not serve" "settings['$name']['maxDuration'] = 2678399"
  paid_watch 3 "does not serve" "settings['$name']['maxPageSize'] = 999"
  paid_watch 3 "does not serve" "settings['$name']['enabled'] = False"
  paid_watch 3 "could not be read" "del settings['$name']"
done
paid_watch 0 "within thresholds" "settings['workersInvocationsAdaptive'].update(notOlderThan=2678400, maxDuration=2678400, maxPageSize=1000)"
for broken in "settings['workersInvocationsAdaptive']['maxDuration'] = None" "del settings['workersInvocationsAdaptive']" 'del cycle[0]["dimensions"]["date"]'; do
  paid_watch 2 "billing period requests" "$broken; cycle[0]['sum']['requests'] = 9000000"
  paid_watch 2 "billing period CPU" "$broken; cycle[0]['sum']['cpuTimeUs'] = 25000000000"
done
paid_watch 0 "31 day query: 2029-12-19" 'cycle.append(month("other", 0, 0)); cycle[1]["dimensions"]["date"] = "2029-12-19"'
paid_watch 3 "Pages Functions" 'cycle[0] = month("dump-this-mcp", 300000, 1000); cycle_pages.append(month("a-site", 1, 0))'
paid_watch 3 "row limit" 'cycle.extend(month("s%d" % i, 0, 0) for i in range(999))'
paid_watch 3 "sampled estimates" 'cycle[0] = month("dump-this-mcp", 6400001, 1000, 2)'
paid_watch 3 "sampled estimates" 'cycle[0] = month("dump-this-mcp", 300000, 19200001000, 2)'
paid_watch 3 "invocations of the Worker are sampled" 'worker[0]["avg"]["sampleInterval"] = 2'
paid_watch 0 "within thresholds" 'cycle[0] = month("dump-this-mcp", 6400000, 19200000000, 2)'

status=0
python3 -I "$ROOT/scripts/mcp-production-watch.py" --fixture "$WORK/paid.json" >/dev/null || status=$?
if [ "$status" -eq 2 ]; then ok; else no "the free plan did not keep its limits on the paid numbers: $status"; fi
if python3 -I - "$ROOT/scripts/mcp-production-watch.py" "$ROOT/scripts/mcp-production-preflight.py" <<'PY'
import contextlib
import datetime
import io
import json
import os
import runpy
import sys
import urllib.error
import urllib.request

watch, preflight = runpy.run_path(sys.argv[1]), runpy.run_path(sys.argv[2])
os.environ.update(CLOUDFLARE_API_TOKEN="t", CLOUDFLARE_ACCOUNT_ID="a", CLOUDFLARE_ZONE_ID="z")


def main(module, args, answer):
    urllib.request.urlopen = lambda request, timeout: io.BytesIO(json.dumps(answer(request)).encode())
    sys.argv = ["x", *args]
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        return module["main"]()


def account(plan_price, plan_id="x"):
    def answer(request):
        path = request.full_url
        if "/zones?" in path:
            result = [{"id": "z", "name": "gripp.link", "account": {"id": "a"}}]
        elif path.endswith("/subscriptions"):
            result = [{"rate_plan": {"id": plan_id}, "state": "Paid", "price": plan_price}]
        else:
            result = []
        return {"success": True, "result": result}

    return answer


assert main(preflight, [], account(0)) == 0
assert main(preflight, ["--plan", "paid"], account(0)) == 1
assert main(preflight, [], account(5)) == 1
assert main(preflight, ["--plan", "paid"], account(5, "workers_paid")) == 0
for part in ("settings {", "workersInvocationsAdaptive { enabled maxDuration maxPageSize notOlderThan }", "pagesFunctionsInvocationsAdaptiveGroups { enabled maxDuration maxPageSize notOlderThan }", "dimensions { date scriptName } avg { sampleInterval } sum { requests cpuTimeUs }"):
    assert part in watch["CYCLE_QUERY"], part

asked = []


def analytics(failing, worker_status="success"):
    def answer(request):
        body = json.loads(request.data)
        asked.append(body)
        if body["query"] == watch["CYCLE_QUERY"]:
            if failing:
                raise urllib.error.URLError("down")
            rows = [{"dimensions": {"date": "d", "scriptName": "dump-this-mcp"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 5, "cpuTimeUs": 1}}]
            served = {"enabled": True, "maxDuration": 2764800, "maxPageSize": 10000, "notOlderThan": 7776000}
            settings = {"workersInvocationsAdaptive": served, "pagesFunctionsInvocationsAdaptiveGroups": served}
            return {"data": {"viewer": {"accounts": [{"settings": settings, "cycle": rows, "cyclePages": []}]}}}
        if body["query"] == watch["ZONE_QUERY"]:
            return {"data": {"viewer": {"zones": [{"edge": [{"count": 5, "dimensions": {"edgeResponseStatus": 200}}]}]}}}
        worker = [{"dimensions": {"status": worker_status}, "avg": {"sampleInterval": 1}, "sum": {"requests": 5, "errors": 0}, "quantiles": {"cpuTimeP99": 1}}]
        totals = [{"dimensions": {"date": "d", "scriptName": "dump-this-mcp"}, "avg": {"sampleInterval": 1}, "sum": {"requests": 5}}]
        return {"data": {"viewer": {"accounts": [{"worker": worker, "account": totals, "pages": []}]}}}

    return answer


assert main(watch, ["--plan", "paid"], analytics(False)) == 0
period = [b for b in asked if b["query"] == watch["CYCLE_QUERY"]]
assert len(period) == 1
span = datetime.datetime.strptime(period[0]["variables"]["until"], watch["STAMP"]) - datetime.datetime.strptime(period[0]["variables"]["start"], watch["STAMP"])
assert span == datetime.timedelta(days=31), span
asked.clear()
assert main(watch, [], analytics(False)) == 0
assert not [b for b in asked if b["query"] == watch["CYCLE_QUERY"]]
assert main(watch, ["--plan", "paid"], analytics(True)) == 3
assert main(watch, ["--plan", "paid"], analytics(True, "exceededResources")) == 2
assert "cycle: workersInvocationsAdaptive(limit: 1000, filter: {datetime_geq: $start" in watch["CYCLE_QUERY"]
assert "cyclePages: pagesFunctionsInvocationsAdaptiveGroups(limit: 1000, filter: {datetime_geq: $start" in watch["CYCLE_QUERY"]
PY
then ok; else no "a main() does not wire the plan"; fi

for text in 'scriptName: $script, datetime_geq: $since' 'datetime_geq: $midnight' 'dimensions { date scriptName }' 'clientRequestHttpHost: $host'; do
  if grep -qF "$text" "$ROOT/scripts/mcp-production-watch.py"; then ok; else no "the watch query lost: $text"; fi
done

python3 -I - "$ROOT" "$WORK/empty.out" <<'PY'
import json
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

class Empty(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["content-length"])))
        if request["method"] == "tools/list":
            result = {"tools": []}
        else:
            result = {"structuredContent": {"items": [], "total": 0, "snapshotId": "0"}, "content": [{"text": ""}]}
        body = json.dumps({"jsonrpc": "2.0", "id": request["id"], "result": result}).encode()
        self.send_response(200)
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

server = ThreadingHTTPServer(("127.0.0.1", 0), Empty)
threading.Thread(target=server.serve_forever, daemon=True).start()
done = subprocess.run([sys.executable, "-I", sys.argv[1] + "/scripts/mcp-verify.py", f"http://127.0.0.1:{server.server_port}/mcp", "--commit", "0" * 40], capture_output=True, text=True)
open(sys.argv[2], "w").write(f"exit {done.returncode}\n{done.stdout}")
PY
if grep -q "^exit 1" "$WORK/empty.out" && grep -q "^FAIL list_catalog returns" "$WORK/empty.out" && grep -q "items equal the checkout" "$WORK/empty.out"; then ok; else no "an empty server passed the verification: $(cat "$WORK/empty.out")"; fi

if python3 -I - "$ROOT/scripts/mcp-production-preflight.py" "$ROOT" <<'PY'
import copy
import json
import runpy
import sys
from pathlib import Path

module = runpy.run_path(sys.argv[1])
state, Refused = module["state"], module["Refused"]
NAME, HOST = "dump-this-mcp", "dump-this-mcp.gripp.link"
free = {"/zones": [{"id": "z", "name": "gripp.link", "account": {"id": "a"}}], "scripts": [{"id": "other"}], "domains": [{"id": "9", "hostname": "x.gripp.link", "service": "other"}], "dns_records": [], "routes": [{"pattern": "x.gripp.link/*"}], "subscriptions": [{"rate_plan": {"id": "free", "public_name": "Free Plan"}, "state": "Paid", "price": 0}, {"rate_plan": {"id": "r2", "public_name": "R2 Paid"}, "state": "Paid", "price": 0}]}
ours = copy.deepcopy(free)
ours["scripts"].append({"id": NAME})
ours["domains"].append({"id": "d1", "hostname": HOST, "service": NAME})
ours["dns_records"] = [{"name": HOST, "meta": {"origin_worker_id": "d1"}}]


def run(world, info=None, success=True, account="a", plan="free", known=("x",)):
    paths = {
        "/zones?name=gripp.link": "/zones",
        "/accounts/a/workers/scripts": "scripts",
        "/accounts/a/workers/domains": "domains",
        "/zones/z/dns_records?name.exact=dump-this-mcp.gripp.link&per_page=100": "dns_records",
        "/zones/z/workers/routes": "routes",
        "/accounts/a/subscriptions": "subscriptions",
    }

    def get(path):
        key = paths[path]
        return {"success": success, "result": world[key], **({"result_info": info} if info else {})}

    return state(get, account, NAME, HOST, plan, known)


def refused(change, base=ours, **options):
    world = copy.deepcopy(base)
    change(world)
    try:
        run(world, **options)
    except Refused:
        return
    raise AssertionError(f"accepted {world} {options}")


assert run(free) == "free"
assert run(ours) == "ours"
keep = lambda w: None
refused(keep, success=False)


def subscribed(state_name, price, label="Workers Paid"):
    return lambda w: w["subscriptions"].append({"rate_plan": {"id": "x", "public_name": label}, "state": state_name, "price": price})


def accepted(change, plan):
    world = copy.deepcopy(free)
    change(world)
    assert run(world, plan=plan) == "free"


accepted(subscribed("Paid", 5), "paid")
accepted(subscribed("Expired", 5), "free")
assert module["PAID_RATE_PLAN_IDS"] == ("workers_paid",)


def recorded(rate_plan_id, state_name="Paid"):
    world = copy.deepcopy(free)
    world["subscriptions"].append({"rate_plan": {"id": rate_plan_id, "public_name": "Workers Paid"}, "state": state_name, "price": 5})
    return world


real = module["PAID_RATE_PLAN_IDS"]
assert run(recorded("workers_paid"), plan="paid", known=real) == "free"
for unknown in ("workers_paid_v2", "WORKERS_PAID", "workers", "r2_paid", None):
    refused(keep, base=recorded(unknown), plan="paid", known=real)
refused(keep, base=recorded("workers_paid", "Cancelled"), plan="paid", known=real)
refused(keep, base=recorded("workers_paid"), known=real)
paid_world = copy.deepcopy(free)
subscribed("Paid", 5)(paid_world)
refused(keep, base=paid_world, plan="paid", known=())
refused(keep, base=free, plan="paid")
refused(keep, base=paid_world, plan="paid", known=("other",))
refused(lambda w: w["subscriptions"].clear(), base=free)
for bad in ("Cancelled", "Failed", "AwaitingPayment", "Expired"):
    refused(subscribed(bad, 5), base=free, plan="paid")
for live in ("Paid", "Provisioned", "Trial", "Cancelled", "AwaitingPayment"):
    refused(subscribed(live, 5), base=free)
refused(subscribed("Paid", 5, "Developer Bundle"), base=free)
refused(subscribed("Paid", None, "Developer Bundle"), base=free)
refused(subscribed("Paid", 0, "Workers Something"), base=free)
config = json.loads((Path(sys.argv[2]) / "mcp/wrangler.production.jsonc").read_text(encoding="utf-8"))
assert module["DEFAULT_NAME"] == config["name"] and module["DEFAULT_HOST"] == config["routes"][0]["pattern"]
refused(keep, info={"cursor": "next"})
refused(keep, info={"cursors": {"after": "next"}})
refused(keep, base=free, info={"per_page": 1, "count": 1})
refused(keep, info={"total_count": 9})
refused(keep, info={"total_pages": 2})
refused(lambda w: w["/zones"].clear(), base=free)
refused(lambda w: w["scripts"].append({"id": NAME}), base=free)
refused(lambda w: w["domains"].append({"id": "d2", "hostname": HOST, "service": "other"}), base=free)
refused(lambda w: w["domains"].append({"id": "d2", "hostname": "y.gripp.link", "service": NAME}), base=free)
refused(lambda w: w["dns_records"].append({"name": HOST, "meta": {}}), base=free)
refused(lambda w: w["routes"].append({"pattern": "*.gripp.link/*"}), base=free)
refused(lambda w: w["routes"].append({"pattern": "*gripp.link/*"}))
refused(lambda w: w["domains"][-1].update(service="other"))
refused(lambda w: w["domains"].append({"id": "d3", "hostname": "y.gripp.link", "service": NAME}))
refused(lambda w: w["scripts"].pop())
refused(lambda w: w["dns_records"].clear())
refused(lambda w: w["dns_records"].append({"name": HOST, "meta": {}}))
refused(lambda w: w["dns_records"][0]["meta"].update(origin_worker_id="d9"))
refused(lambda w: (w["domains"][-1].update(id=None), w["dns_records"][0].update(meta={})))
PY
then ok; else no "the preflight accepts a state it must refuse"; fi
for unset in CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID; do
  status=0
  env CLOUDFLARE_API_TOKEN=x CLOUDFLARE_ACCOUNT_ID=y env -u "$unset" python3 -I "$ROOT/scripts/mcp-production-preflight.py" >/dev/null 2>&1 || status=$?
  if [ "$status" -eq 1 ]; then ok; else no "the preflight ran without $unset: $status"; fi
done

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
