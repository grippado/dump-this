#!/usr/bin/env bash
set -euo pipefail

HOST=dump-this-mcp-debug.gripp.link
ROOT=$(cd "$(dirname "$0")/.." && pwd)

die() {
  echo "deploy-mcp-debug: $1" >&2
  exit 1
}

dry_run=0
days=7
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry_run=1 ;;
    --days)
      [ $# -ge 2 ] || die "--days needs a number"
      days=$2
      shift
      ;;
    *) die "usage: deploy-mcp-debug.sh [--dry-run] [--days 1..14]" ;;
  esac
  shift
done

[[ "$days" =~ ^([1-9]|1[0-4])$ ]] || die "--days must be between 1 and 14"

if [ "$dry_run" -eq 0 ]; then
  [ -z "${CI:-}" ] || die "a deploy never runs in CI"
  [ "${CONFIRM_DEBUG_DEPLOY:-}" = "$HOST" ] || die "set CONFIRM_DEBUG_DEPLOY=$HOST after the deploy is approved"
  [ -z "$(git -C "$ROOT" status --porcelain)" ] || die "the working tree has changes"
  git -C "$ROOT" fetch --quiet origin main
  git -C "$ROOT" merge-base --is-ancestor HEAD FETCH_HEAD || die "HEAD is not on origin/main"
fi

commit=$(git -C "$ROOT" rev-parse HEAD)
expires=$(python3 -I -c 'import datetime,sys
print((datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%SZ"))' "$days")

args=(deploy --config wrangler.debug.jsonc --var "SOURCE_COMMIT:$commit" --var "EXPIRES_AT:$expires")
if [ "$dry_run" -eq 1 ]; then
  args+=(--dry-run --outdir .wrangler/dry-run-debug)
fi

echo "deploy-mcp-debug: host $HOST, commit $commit, expires $expires"
cd "$ROOT/mcp"
exec pnpm exec wrangler "${args[@]}"
