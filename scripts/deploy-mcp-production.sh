#!/usr/bin/env bash
set -euo pipefail

HOST=dump-this-mcp.gripp.link
ROOT=$(cd "$(dirname "$0")/.." && pwd)

die() {
  echo "deploy-mcp-production: $1" >&2
  exit 1
}

dry_run=0
rollback=0
plan=free
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry_run=1 ;;
    --rollback) rollback=1 ;;
    --plan)
      plan="${2:-}"
      [ $# -lt 2 ] || shift
      ;;
    *) die "usage: deploy-mcp-production.sh [--plan free|paid] [--dry-run] [--rollback]" ;;
  esac
  shift
done

case "$plan" in
  free) config=wrangler.production.jsonc ;;
  paid) config=wrangler.production.paid.jsonc ;;
  *) die "usage: --plan is free or paid" ;;
esac

if [ "$dry_run" -eq 0 ]; then
  [ -z "${CI:-}" ] || die "a deploy never runs in CI"
  [ "${CONFIRM_PRODUCTION_DEPLOY:-}" = "$HOST" ] || die "set CONFIRM_PRODUCTION_DEPLOY=$HOST after the deploy is approved"
  { [ -t 0 ] && [ -t 1 ]; } || die "run it in a terminal without pipes, so Wrangler asks before it replaces a domain or DNS record"
  [ -z "$(git -C "$ROOT" status --porcelain --untracked-files=all)" ] || die "the working tree has changes"
  for file in "$ROOT"/mcp/.env "$ROOT"/mcp/.env.*; do
    [ ! -e "$file" ] || die "Wrangler would load $(basename "$file") from mcp/; move it away"
  done
  git -C "$ROOT" fetch --quiet origin main
  git -C "$ROOT" merge-base --is-ancestor HEAD FETCH_HEAD || die "HEAD is not on origin/main"
  if [ "$(git -C "$ROOT" rev-parse HEAD)" != "$(git -C "$ROOT" rev-parse FETCH_HEAD)" ]; then
    [ "$rollback" -eq 1 ] || die "HEAD is behind origin/main; pass --rollback to deploy an older commit on purpose"
  fi
fi

commit=$(git -C "$ROOT" rev-parse HEAD)

for name in $(compgen -e); do
  case "$name" in
    CLOUDFLARE_API_TOKEN | CLOUDFLARE_ACCOUNT_ID) ;;
    CLOUDFLARE_* | WRANGLER_* | CF_*) unset "$name" ;;
  esac
done

args=(deploy --config "$config" --env "" --var "SOURCE_COMMIT:$commit")
if [ "$dry_run" -eq 1 ]; then
  args+=(--dry-run --outdir .wrangler/dry-run)
fi

export WRANGLER_SEND_METRICS=false
echo "deploy-mcp-production: host $HOST, commit $commit, plan $plan"
cd "$ROOT/mcp"
if [ "$dry_run" -eq 0 ]; then
  pnpm install --frozen-lockfile
  python3 -I "$ROOT/scripts/mcp-production-preflight.py" --plan "$plan" || die "the preflight refused, nothing was deployed"
fi
CI=false exec pnpm exec wrangler "${args[@]}"
