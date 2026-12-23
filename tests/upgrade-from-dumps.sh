#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "uso: tests/upgrade-from-dumps.sh <claude|codex|all> --dumps-repo CAMINHO --old-rev REV [--new-ref REF]" >&2
  exit 2
}

HARNESS="${1:-}"
[[ -n "$HARNESS" ]] || usage
shift
DUMPS=""
OLD=""
NEW="HEAD"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dumps-repo) DUMPS="${2:-}"; shift 2 ;;
    --old-rev) OLD="${2:-}"; shift 2 ;;
    --new-ref) NEW="${2:-}"; shift 2 ;;
    *) usage ;;
  esac
done
case "$HARNESS" in claude|codex|all) ;; *) usage ;; esac
[[ -n "$DUMPS" && -n "$OLD" ]] || usage

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude 2>/dev/null || true)}"
CODEX_BIN="${CODEX_BIN:-$(command -v codex 2>/dev/null || true)}"

git -C "$DUMPS" rev-parse --verify -q "$OLD^{commit}" >/dev/null || { echo "rev inexistente no dumps: $OLD" >&2; exit 2; }
git -C "$REPO" rev-parse --verify -q "$NEW^{commit}" >/dev/null || { echo "ref inexistente: $NEW" >&2; exit 2; }
git -C "$DUMPS" show "$OLD:.claude-plugin/marketplace.json" >/dev/null 2>&1 || { echo "o rev $OLD do dumps não tem marketplace (anterior a #15)" >&2; exit 2; }

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); echo "  ok   $*"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $*"; }
check() {
  local label="$1"
  shift
  if "$@"; then ok "$label"; else bad "$label"; fi
}

WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-upgrade.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

file_hash() { shasum -a 256 "$1" | cut -d' ' -f1; }
hash_new() { git -C "$REPO" show "$NEW:$1" | shasum -a 256 | cut -d' ' -f1; }
sha_new() { git -C "$REPO" rev-parse "$NEW^{commit}"; }
if git -C "$REPO" show-ref --verify -q "refs/tags/$NEW"; then
  PIN="\"ref\": \"$NEW\""
else
  PIN="\"sha\": \"$(sha_new)\""
fi

snapshot_real() {
  local f
  for f in "$HOME/.claude/plugins/installed_plugins.json" "$HOME/.claude-alt/plugins/installed_plugins.json" "$HOME/.codex/config.toml"; do
    if [[ -f "$f" ]]; then shasum -a 256 "$f"; else echo "absent $f"; fi
  done
}
REAL_BEFORE="$(snapshot_real)"

old_dumps() {
  local dir="$1"
  rm -rf "$dir"
  git clone -q "$DUMPS" "$dir"
  git -C "$dir" -c advice.detachedHead=false checkout -q "$OLD"
}

commit_all() {
  git -C "$1" add -A
  git -C "$1" -c user.name=sandbox -c user.email=sandbox@example.invalid -c commit.gpgsign=false commit -q -m "$2"
}

point_claude_at_standalone() {
  local dir="$1"
  cat > "$dir/.claude-plugin/marketplace.json" <<EOF
{
  "name": "dumps",
  "owner": {"name": "Grippado"},
  "plugins": [
    {"name": "dump-this", "source": {"source": "url", "url": "file://$REPO", $PIN}, "description": "dump-this"}
  ]
}
EOF
  commit_all "$dir" "dump-this now comes from the standalone repo"
}

point_codex_at_standalone() {
  local dir="$1"
  cat > "$dir/.agents/plugins/marketplace.json" <<EOF
{
  "name": "dumps",
  "interface": {"displayName": "Dumps"},
  "plugins": [
    {"name": "dump-this", "source": {"source": "url", "url": "file://$REPO", $PIN}, "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"}, "category": "Productivity"}
  ]
}
EOF
  commit_all "$dir" "dump-this now comes from the standalone repo"
}

run_claude() {
  echo "claude: dumps@$OLD -> repo standalone @$NEW (ID dump-this@dumps)"
  [[ -n "$CLAUDE_BIN" ]] || { echo "  skip claude ausente"; return 0; }
  local cfg="$WORK/cc" home="$WORK/cch" mk="$WORK/claude-dumps"
  mkdir -p "$cfg" "$home"
  local c=(env HOME="$home" CLAUDE_CONFIG_DIR="$cfg" "$CLAUDE_BIN")
  local inst="$cfg/plugins/installed_plugins.json" id="dump-this@dumps" before after path
  old_dumps "$mk"
  check "marketplace add (dumps no rev antigo)" "${c[@]}" plugin marketplace add "$mk" >/dev/null 2>&1
  check "install no rev antigo" "${c[@]}" plugin install "$id" --scope user >/dev/null 2>&1
  before="$(jq -r --arg id "$id" '.plugins[$id][0].version // empty' "$inst" 2>/dev/null || true)"
  check "instalado a partir do layout antigo" test -n "$before"
  point_claude_at_standalone "$mk"
  check "marketplace update" "${c[@]}" plugin marketplace update dumps >/dev/null 2>&1
  check "plugin update" "${c[@]}" plugin update "$id" --scope user >/dev/null 2>&1
  after="$(jq -r --arg id "$id" '.plugins[$id][0].version // empty' "$inst")"
  path="$(jq -r --arg id "$id" '.plugins[$id][0].installPath // empty' "$inst")"
  check "versão mudou" test "$before" != "$after"
  check "ID continua $id" test "$(jq -r --arg id "$id" '.plugins | keys | map(select(. == $id)) | length' "$inst")" = 1
  check "commit == $NEW" test "$(jq -r --arg id "$id" '.plugins[$id][0].gitCommitSha' "$inst")" = "$(sha_new)"
  check "SKILL.md == $NEW" test "$(file_hash "$path/skills/dump-this/SKILL.md")" = "$(hash_new skills/dump-this/SKILL.md)"
  check "plugin segue habilitado" test "$(jq -r --arg id "$id" '.enabledPlugins[$id] // empty' "$cfg/settings.json")" = true
  check "um único dump-this instalado" test "$(jq -r '.plugins | keys | map(select(startswith("dump-this@"))) | length' "$inst")" = 1
}

run_codex() {
  echo "codex: dumps@$OLD -> repo standalone @$NEW (ID dump-this@dumps)"
  [[ -n "$CODEX_BIN" ]] || { echo "  skip codex ausente"; return 0; }
  git -C "$DUMPS" show "$OLD:.agents/plugins/marketplace.json" >/dev/null 2>&1 || { echo "  skip: rev $OLD sem marketplace Codex"; return 0; }
  local ch="$WORK/cx" home="$WORK/cxh" mk="$WORK/codex-dumps"
  mkdir -p "$ch" "$home"
  local x=(env HOME="$home" CODEX_HOME="$ch" "$CODEX_BIN")
  local id="dump-this@dumps" before after v1
  old_dumps "$mk"
  check "marketplace add (dumps no rev antigo)" "${x[@]}" plugin marketplace add "$mk" >/dev/null 2>&1
  check "plugin add no rev antigo" "${x[@]}" plugin add "$id" >/dev/null 2>&1
  before="$("${x[@]}" plugin list 2>&1 | awk -v id="$id" '$1 == id {print $4}')"
  check "instalado a partir do layout antigo" test -n "$before"
  point_codex_at_standalone "$mk"
  check "plugin add (upgrade pelo mesmo ID)" "${x[@]}" plugin add "$id" >/dev/null 2>&1
  after="$("${x[@]}" plugin list 2>&1 | awk -v id="$id" '$1 == id {print $4}')"
  v1="$(git -C "$REPO" show "$NEW:plugin.json" | jq -r .version)"
  check "versão do plugin == $v1" test "$after" = "$v1"
  check "SKILL.md == $NEW" test "$(file_hash "$ch/plugins/cache/dumps/dump-this/$v1/skills/dump-this/SKILL.md")" = "$(hash_new skills/dump-this/SKILL.md)"
  check "plugin segue habilitado" bash -c "grep -A1 'plugins.\"$id\"' \"$ch/config.toml\" | grep -q 'enabled = true'"
}

case "$HARNESS" in
  claude) run_claude ;;
  codex) run_codex ;;
  all) run_claude; run_codex ;;
esac

check "perfil real intacto" test "$REAL_BEFORE" = "$(snapshot_real)"
echo "resultado: $PASS ok, $FAIL falhas"
[[ "$FAIL" -eq 0 ]]
