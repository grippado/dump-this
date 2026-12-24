#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-vgate.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
expect_pass() {
  local label="$1"
  shift
  if "$@" >"$WORK/out" 2>&1; then
    pass=$((pass + 1)); echo "  ok   $label"
  else
    fail=$((fail + 1)); echo "  FAIL $label"; sed 's/^/       /' "$WORK/out"
  fi
}
expect_fail() {
  local label="$1" needle="$2"
  shift 2
  local rc=0
  "$@" >"$WORK/out" 2>&1 || rc=$?
  if [[ "$rc" -eq 1 ]] && grep -qF -- "$needle" "$WORK/out"; then
    pass=$((pass + 1)); echo "  ok   $label"
  else
    fail=$((fail + 1)); echo "  FAIL $label (rc=$rc, mensagem esperada: $needle)"; sed 's/^/       /' "$WORK/out"
  fi
}

fresh() {
  rm -rf "$WORK/r"
  mkdir -p "$WORK/r"
  tar --exclude=.git -cf - -C "$REPO" . | tar -xf - -C "$WORK/r"
}

GATE=("bash" "$WORK/r/scripts/check-version.sh")

fresh
expect_pass "repo íntegro passa" "${GATE[@]}"

fresh
jq '.version="9.9.9"' "$WORK/r/plugin.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/plugin.json"
expect_fail "plugin.json divergente falha" "SKILL.md metadata.version difere de 9.9.9" "${GATE[@]}"

fresh
sed -i.bak 's/  version: "[0-9.]*"/  version: "0.0.1"/' "$WORK/r/skills/dump-this/SKILL.md"
expect_fail "SKILL.md divergente falha" "SKILL.md metadata.version difere" "${GATE[@]}"

fresh
sed -i.bak 's#<span>Version [0-9.]*</span>#<span>Version 0.0.1</span>#' "$WORK/r/site/skill/index.html"
expect_fail "site divergente falha" "site/skill/index.html sem" "${GATE[@]}"

fresh
jq '.version="1.3.0"' "$WORK/r/.claude-plugin/plugin.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.claude-plugin/plugin.json"
expect_fail "version divergente no manifest Claude falha" ".claude-plugin/plugin.json version difere" "${GATE[@]}"

fresh
jq 'del(.version)' "$WORK/r/.claude-plugin/plugin.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.claude-plugin/plugin.json"
expect_fail "manifest Claude sem version falha" ".claude-plugin/plugin.json version difere" "${GATE[@]}"

fresh
jq '.plugins[0].version="1.3.0"' "$WORK/r/.claude-plugin/marketplace.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.claude-plugin/marketplace.json"
expect_fail "version divergente no marketplace Claude falha" "marketplace.json plugins[0].version difere" "${GATE[@]}"

fresh
jq 'del(.plugins[0].version)' "$WORK/r/.claude-plugin/marketplace.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.claude-plugin/marketplace.json"
expect_fail "marketplace Claude sem version falha" "marketplace.json plugins[0].version difere" "${GATE[@]}"

fresh
jq '.plugins[0].version="1.5.1"' "$WORK/r/.agents/plugins/marketplace.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.agents/plugins/marketplace.json"
expect_fail "marketplace Codex com version fixa falha" "não deve fixar version" "${GATE[@]}"

fresh
jq '.plugins += [{"name":"outro","source":"./"}]' "$WORK/r/.claude-plugin/marketplace.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/.claude-plugin/marketplace.json"
expect_fail "marketplace com plugin extra falha" "lista plugins inesperados" "${GATE[@]}"

fresh
jq '.version="1.3.0"' "$WORK/r/community/dump-this/.claude-plugin/plugin.json" > "$WORK/p.tmp" && mv "$WORK/p.tmp" "$WORK/r/community/dump-this/.claude-plugin/plugin.json"
expect_fail "version divergente no bundle Community falha" "community/dump-this/.claude-plugin/plugin.json version difere" "${GATE[@]}"

echo "resultado: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
