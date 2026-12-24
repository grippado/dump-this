#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "uso: tests/install-sandbox.sh <claude|codex|all> [--market-name dumps|dump-this] [--from REF] [--to REF]" >&2
  exit 2
}

HARNESS="${1:-}"
[[ -n "$HARNESS" ]] || usage
shift
MARKET="dump-this"
FROM=""
TO=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --market-name) MARKET="${2:-}"; shift 2 ;;
    --from) FROM="${2:-}"; shift 2 ;;
    --to) TO="${2:-}"; shift 2 ;;
    *) usage ;;
  esac
done
case "$HARNESS" in claude|codex|all) ;; *) usage ;; esac
case "$MARKET" in dumps|dump-this) ;; *) usage ;; esac

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude 2>/dev/null || true)}"
CODEX_BIN="${CODEX_BIN:-$(command -v codex 2>/dev/null || true)}"
FROM="${FROM:-v1.3.0}"
TO="${TO:-HEAD}"

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $*"; }
check() {
  local label="$1"
  shift
  if "$@"; then ok "$label"; else bad "$label"; fi
}

git -C "$REPO" rev-parse --verify -q "$FROM^{commit}" >/dev/null || { echo "ref inexistente: $FROM" >&2; exit 2; }
git -C "$REPO" rev-parse --verify -q "$TO^{commit}" >/dev/null || { echo "ref inexistente: $TO" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-sandbox.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

sha_of() { git -C "$REPO" rev-parse "$1^{commit}"; }
pin_field() {
  if git -C "$REPO" show-ref --verify -q "refs/tags/$1"; then
    printf '"ref": "%s"' "$1"
  elif git -C "$REPO" rev-parse --verify -q "$1^{commit}" >/dev/null; then
    printf '"sha": "%s"' "$(sha_of "$1")"
  else
    printf '"ref": "%s"' "$1"
  fi
}
file_hash_at() { git -C "$REPO" show "$1:$2" | shasum -a 256 | cut -d' ' -f1; }
manifest_version_at() { git -C "$REPO" show "$1:.claude-plugin/plugin.json" | jq -r '.version // empty'; }
file_hash() { shasum -a 256 "$1" | cut -d' ' -f1; }

snapshot_real() {
  local f
  for f in "$HOME/.claude/plugins/installed_plugins.json" "$HOME/.claude-alt/plugins/installed_plugins.json" "$HOME/.codex/config.toml"; do
    if [[ -f "$f" ]]; then shasum -a 256 "$f"; else echo "absent $f"; fi
  done
}
REAL_BEFORE="$(snapshot_real)"

new_market() {
  local dir="$1" name="$2" ref="$3" kind="$4" pin
  pin="$(pin_field "$ref")"
  rm -rf "$dir"
  mkdir -p "$dir"
  (
    cd "$dir"
    git init -q -b main
    if [[ "$kind" == claude ]]; then
      mkdir -p .claude-plugin
      cat > .claude-plugin/marketplace.json <<EOF
{
  "name": "$name",
  "owner": {"name": "sandbox"},
  "plugins": [
    {"name": "dump-this", "source": {"source": "url", "url": "file://$REPO", $pin}, "description": "sandbox"}
  ]
}
EOF
    else
      mkdir -p .agents/plugins
      cat > .agents/plugins/marketplace.json <<EOF
{
  "name": "$name",
  "interface": {"displayName": "sandbox"},
  "plugins": [
    {"name": "dump-this", "source": {"source": "url", "url": "file://$REPO", $pin}, "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"}, "category": "Productivity"}
  ]
}
EOF
    fi
    git add -A
    git -c user.name=sandbox -c user.email=sandbox@example.invalid -c commit.gpgsign=false commit -q -m "pin $ref"
  )
}

repin() {
  local dir="$1" kind="$2" ref="$3" name="$4"
  new_market "$dir" "$name" "$ref" "$kind"
}

run_claude() {
  echo "claude: mercado '$MARKET', $FROM -> $TO -> $FROM"
  [[ -n "$CLAUDE_BIN" ]] || { echo "  skip claude ausente"; return 0; }
  local cfg="$WORK/claude-config" mk="$WORK/claude-market" home="$WORK/claude-home"
  mkdir -p "$cfg" "$home"
  local c=(env HOME="$home" CLAUDE_CONFIG_DIR="$cfg" "$CLAUDE_BIN")
  local id="dump-this@$MARKET"
  new_market "$mk" "$MARKET" "$FROM" claude
  check "marketplace add" "${c[@]}" plugin marketplace add "$mk" >/dev/null 2>&1
  check "install $id" "${c[@]}" plugin install "$id" --scope user >/dev/null 2>&1
  local inst="$cfg/plugins/installed_plugins.json" path
  path="$(jq -r --arg id "$id" '.plugins[$id][0].installPath // empty' "$inst" 2>/dev/null || true)"
  check "installPath existe" test -n "$path" -a -d "$path"
  check "commit instalado == $FROM" test "$(jq -r --arg id "$id" '.plugins[$id][0].gitCommitSha // empty' "$inst")" = "$(sha_of "$FROM")"
  check "SKILL.md == $FROM" test "$(file_hash "$path/skills/dump-this/SKILL.md")" = "$(file_hash_at "$FROM" skills/dump-this/SKILL.md)"
  check "manifest instalado: version == manifest de $FROM" test "$(jq -r '.version // empty' "$path/.claude-plugin/plugin.json")" = "$(manifest_version_at "$FROM")"
  repin "$mk" claude "$TO" "$MARKET"
  check "marketplace update" "${c[@]}" plugin marketplace update "$MARKET" >/dev/null 2>&1
  check "plugin update" "${c[@]}" plugin update "$id" --scope user >/dev/null 2>&1
  path="$(jq -r --arg id "$id" '.plugins[$id][0].installPath' "$inst")"
  check "commit instalado == $TO" test "$(jq -r --arg id "$id" '.plugins[$id][0].gitCommitSha' "$inst")" = "$(sha_of "$TO")"
  check "SKILL.md == $TO" test "$(file_hash "$path/skills/dump-this/SKILL.md")" = "$(file_hash_at "$TO" skills/dump-this/SKILL.md)"
  check "manifest instalado: version == manifest de $TO" test "$(jq -r '.version // empty' "$path/.claude-plugin/plugin.json")" = "$(manifest_version_at "$TO")"
  repin "$mk" claude "$FROM" "$MARKET"
  check "rollback marketplace update" "${c[@]}" plugin marketplace update "$MARKET" >/dev/null 2>&1
  check "rollback plugin update" "${c[@]}" plugin update "$id" --scope user >/dev/null 2>&1
  check "rollback commit == $FROM" test "$(jq -r --arg id "$id" '.plugins[$id][0].gitCommitSha' "$inst")" = "$(sha_of "$FROM")"
  local ncfg="$WORK/claude-config-neg" nmk="$WORK/claude-market-neg"
  mkdir -p "$ncfg"
  local n=(env HOME="$home" CLAUDE_CONFIG_DIR="$ncfg" "$CLAUDE_BIN")
  new_market "$nmk" "$MARKET" "ref-que-nao-existe" claude
  "${n[@]}" plugin marketplace add "$nmk" >/dev/null 2>&1 || true
  if "${n[@]}" plugin install "$id" --scope user >/dev/null 2>&1; then bad "pin inexistente deveria falhar"; else ok "pin inexistente falha"; fi
  check "pin inexistente não deixa cache" test ! -d "$ncfg/plugins/cache/$MARKET/dump-this"
}

codex_version_at() { git -C "$REPO" show "$1:plugin.json" | jq -r .version; }

run_codex() {
  echo "codex: mercado '$MARKET', $FROM -> $TO -> $FROM"
  [[ -n "$CODEX_BIN" ]] || { echo "  skip codex ausente"; return 0; }
  local ch="$WORK/codex-home" mk="$WORK/codex-market" home="$WORK/codex-hhome"
  mkdir -p "$ch" "$home"
  local x=(env HOME="$home" CODEX_HOME="$ch" "$CODEX_BIN")
  local id="dump-this@$MARKET"
  new_market "$mk" "$MARKET" "$FROM" codex
  check "marketplace add" "${x[@]}" plugin marketplace add "$mk" >/dev/null 2>&1
  check "plugin add $id" "${x[@]}" plugin add "$id" >/dev/null 2>&1
  local v0 v1
  v0="$(codex_version_at "$FROM")"
  v1="$(codex_version_at "$TO")"
  check "SKILL.md == $FROM" test "$(file_hash "$ch/plugins/cache/$MARKET/dump-this/$v0/skills/dump-this/SKILL.md")" = "$(file_hash_at "$FROM" skills/dump-this/SKILL.md)"
  if [[ "$v0" == "$v1" && "$(sha_of "$FROM")" != "$(sha_of "$TO")" ]]; then
    bad "plugin.json version igual em $FROM e $TO: o cache do Codex nao atualiza"
  else
    ok "plugin.json version distinta entre refs ($v0 / $v1) ou refs iguais"
  fi
  repin "$mk" codex "$TO" "$MARKET"
  check "plugin add (upgrade)" "${x[@]}" plugin add "$id" >/dev/null 2>&1
  check "SKILL.md == $TO" test "$(file_hash "$ch/plugins/cache/$MARKET/dump-this/$v1/skills/dump-this/SKILL.md")" = "$(file_hash_at "$TO" skills/dump-this/SKILL.md)"
  repin "$mk" codex "$FROM" "$MARKET"
  check "plugin add (rollback)" "${x[@]}" plugin add "$id" >/dev/null 2>&1
  check "rollback: plugin list mostra $v0" bash -c "\"\$@\" plugin list 2>&1 | grep -q \"dump-this@$MARKET.*$v0\"" _ "${x[@]}"
  local nch="$WORK/codex-home-neg" nmk="$WORK/codex-market-neg"
  mkdir -p "$nch"
  local n=(env HOME="$home" CODEX_HOME="$nch" "$CODEX_BIN")
  new_market "$nmk" "$MARKET" "ref-que-nao-existe" codex
  "${n[@]}" plugin marketplace add "$nmk" >/dev/null 2>&1 || true
  if "${n[@]}" plugin add "$id" >/dev/null 2>&1; then bad "pin inexistente deveria falhar"; else ok "pin inexistente falha"; fi
  check "pin inexistente não deixa cache" test ! -d "$nch/plugins/cache/$MARKET/dump-this"
}

case "$HARNESS" in
  claude) run_claude ;;
  codex) run_codex ;;
  all) run_claude; run_codex ;;
esac

REAL_AFTER="$(snapshot_real)"
check "perfil real intacto" test "$REAL_BEFORE" = "$REAL_AFTER"

echo "resultado: $PASS ok, $FAIL falhas"
[[ "$FAIL" -eq 0 ]]
