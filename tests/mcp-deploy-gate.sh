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
if debug.get("name") != local["name"] or debug.get("ratelimits") != local["ratelimits"]:
    errors.append("debug name or rate limit differs from env.debug")
if debug.get("vars") != {**local["vars"], "EXPIRES_AT": ""}:
    errors.append("debug vars must be env.debug plus an empty EXPIRES_AT")
if debug.get("main") != main["main"] or debug.get("compatibility_date") != main["compatibility_date"]:
    errors.append("debug entry point or compatibility date differs")

deploys = re.compile(r"wrangler[^\n]*\b(deploy|publish|versions upload)\b|deploy-mcp-debug|wrangler-action|CLOUDFLARE_API|CF_API")
for path in sorted((root / ".github/workflows").glob("*.y*ml")):
    for line in path.read_text(encoding="utf-8").splitlines():
        if deploys.search(line) and "--dry-run" not in line:
            errors.append(f"{path.name}: {line.strip()}")
scripts = json.loads((root / "mcp/package.json").read_text(encoding="utf-8"))["scripts"]
for name, command in scripts.items():
    if "wrangler deploy" in command and "--dry-run" not in command:
        errors.append(f"package script {name} deploys")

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
fixture && edit mcp/wrangler.debug.jsonc 'del data["ratelimits"]' && refused "no rate limit"
fixture && edit mcp/package.json 'data["scripts"]["ship"]="wrangler deploy --config wrangler.debug.jsonc"' && refused "deploy in a package script"
fixture && printf '      - run: bash scripts/deploy-mcp-debug.sh\n' >>"$WORK/repo/.github/workflows/ci.yml" && refused "deploy in a workflow"

deploy() {
  env -u CI -u CONFIRM_DEBUG_DEPLOY "$@" 2>&1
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
says "never runs in CI" CI=true CONFIRM_DEBUG_DEPLOY=dump-this-mcp-debug.gripp.link bash "$S"
says "between 1 and 14" bash "$S" --days 15
says "between 1 and 14" bash "$S" --days 0
says "usage" bash "$S" --yes

if bash "$ROOT/scripts/build-dist.sh" "$WORK/dist" >/dev/null; then
  found=0
  for archive in "$WORK"/dist/*.zip; do
    if unzip -p "$archive" | grep -q "mcp-debug"; then found=1; fi
  done
  if [ "$found" -eq 0 ]; then ok; else no "a released ZIP names the debug address"; fi
else
  no "the dist build failed"
fi

echo "mcp-deploy gate: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
