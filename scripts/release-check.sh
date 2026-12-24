#!/usr/bin/env bash
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO" || exit 2
SKIP_INSTALL=0
for a in "$@"; do
  case "$a" in
    --skip-install) SKIP_INSTALL=1 ;;
    *) echo "uso: scripts/release-check.sh [--skip-install]" >&2; exit 2 ;;
  esac
done

VERSION="$(jq -r .version plugin.json)"
PASS=0
FAIL=0
step() {
  local label="$1"
  shift
  if "$@" >"$WORK/out" 2>&1; then PASS=$((PASS + 1)); echo "ok   $label"; else FAIL=$((FAIL + 1)); echo "FAIL $label"; sed 's/^/     /' "$WORK/out" | tail -15; fi
}
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-release.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

no_tag() {
  local out rc
  git show-ref --verify -q "refs/tags/v$VERSION" && return 1
  out="$(git ls-remote --tags origin "refs/tags/v$VERSION" 2>&1)"
  rc=$?
  [ "$rc" = 0 ] || { echo "cannot reach origin (ls-remote exit $rc), refusing to assume the tag is absent" >&2; return 1; }
  [ -z "$out" ] || { echo "tag already on origin: $out" >&2; return 1; }
  git ls-remote --tags origin 2>/dev/null | grep -q 'refs/tags/v1.3.0$' || { echo "origin answered but does not list v1.3.0, so the answer is not trusted" >&2; return 1; }
}
clean_tree() { [ -z "$(git status --porcelain)" ]; }
changelog_ready() { grep -qE "^## \[(Unreleased|$VERSION)\]" CHANGELOG.md; }
build_twice() {
  scripts/build-dist.sh "$WORK/a" >/dev/null && scripts/build-dist.sh "$WORK/b" >/dev/null && cmp "$WORK/a/SHA256SUMS" "$WORK/b/SHA256SUMS"
}
no_workflow_publishes() {
  ! grep -rEl "gh release|action-gh-release|softprops|npm publish|docker push|marketplace/publish" .github/workflows
}
workflows_read_only() {
  ! grep -rE "^\s+(contents|pages|id-token|packages): write" .github/workflows/ci.yml
}

echo "release-check: version $VERSION, commit $(git rev-parse --short HEAD)"
step "working tree is clean" clean_tree
step "tag v$VERSION is absent locally and on origin (fails closed if origin is unreachable)" no_tag
step "CHANGELOG has an entry for $VERSION" changelog_ready
step "manifests are valid JSON" bash -c 'for f in plugin.json .claude-plugin/plugin.json .claude-plugin/marketplace.json .agents/plugins/marketplace.json skills/dump-this/style-packs/*.json; do jq empty "$f" || exit 1; done'
step "style packs validate" python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
step "version is the same everywhere" bash scripts/check-version.sh
step "guardrails and neutrality" python3 -I scripts/check-guardrails.py
step "policy pages, catalog links and no-network helpers" python3 -I scripts/check-policies.py
step "community bundle has no drift" python3 -I scripts/build-community.py --check
step "community bundle allowlist, limits, versions, specialists" python3 -I scripts/check-community.py
step "docs parity en and pt-BR" python3 -I scripts/check-docs-parity.py
step "generated site has no drift" python3 -I scripts/build-site.py --check
step "version gate tests" bash tests/version-gate.sh
step "dist gate tests" bash tests/dist-gate.sh
step "community gate tests" bash tests/community-gate.sh
step "policy gate tests" bash tests/policy-gate.sh
step "guardrails gate tests" bash tests/guardrails-gate.sh
step "sample page: offline, 360px, keyboard" bash tests/sample-page-gate.sh
step "site: links, tabs, 360px" bash tests/site-gate.sh
step "dist build is reproducible" build_twice
step "no workflow publishes a release, package or image" no_workflow_publishes
step "CI workflow has no write permission" workflows_read_only
if [ "$SKIP_INSTALL" = 0 ]; then
  for from in v1.3.0 v1.4.0 v1.4.1 v1.5.0 v1.5.1 v1.6.0; do
    git show-ref --verify -q "refs/tags/$from" || { echo "FAIL missing local tag $from, run git fetch --tags"; FAIL=$((FAIL + 1)); continue; }
    step "clean install, upgrade $from to HEAD and rollback, Claude and Codex, dump-this@dump-this" bash tests/install-sandbox.sh all --market-name dump-this --from "$from" --to HEAD
    step "clean install, upgrade $from to HEAD and rollback, Claude and Codex, dump-this@dumps" bash tests/install-sandbox.sh all --market-name dumps --from "$from" --to HEAD
  done
fi

echo
echo "dist checksums (local build, not published):"
cat "$WORK/a/SHA256SUMS" 2>/dev/null
echo
echo "$PASS ok, $FAIL failed"
[ "$FAIL" = 0 ]
