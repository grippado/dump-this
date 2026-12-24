#!/usr/bin/env bash
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
from="${1:-}"; to="${2:-}"
[ -n "$from" ] && [ -n "$to" ] || { echo "uso: tests/remote-smoke.sh <tag-origem> <tag-destino>" >&2; exit 2; }
url="https://github.com/grippado/dump-this.git"
fail=0
for tag in "$from" "$to"; do
  git ls-remote --exit-code --tags "$url" "refs/tags/$tag" >/dev/null 2>&1; rc=$?
  if [ "$rc" != 0 ]; then echo "FAIL tag $tag is not on the remote (rc=$rc), stopping before any install"; exit 1; fi
  echo "ok   remote tag $tag present"
  remote_sha="$(git ls-remote --tags "$url" "refs/tags/$tag^{}" | awk '{print $1}')"
  git -C "$root" rev-parse --verify -q "refs/tags/$tag^{commit}" >/dev/null || git -C "$root" fetch -q --tags origin
  if [ -n "$remote_sha" ] && [ "$(git -C "$root" rev-parse "$tag^{commit}")" = "$remote_sha" ]; then echo "ok   local and remote $tag point to the same commit"; else echo "FAIL $tag differs between local and remote, stopping"; exit 1; fi
done
for market in dump-this dumps; do
  bash "$root/tests/install-sandbox.sh" all --market-name "$market" --from "$from" --to "$to" --remote || fail=1
done
[ "$fail" = 0 ] && echo "remote smoke $from -> $to -> $from: all ok" || echo "remote smoke FAILED"
exit "$fail"
