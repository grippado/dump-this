#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-cgate.XXXXXX")"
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

B="$WORK/r/community/dump-this"
GATE=(python3 -I "$WORK/r/scripts/check-community.py" "$WORK/r")
DRIFT=(python3 -I "$WORK/r/scripts/build-community.py" --check)

fresh
expect_pass "bundle íntegro passa" "${GATE[@]}"
expect_pass "bundle igual ao gerado da fonte canônica" "${DRIFT[@]}"

fresh; printf 'print(1)\n' > "$B/skills/dump-this/x.py"
expect_fail "arquivo .py recusado" "tipo fora da allowlist" "${GATE[@]}"

fresh; printf '<html></html>\n' > "$B/skills/dump-this/x.html"
expect_fail "arquivo .html recusado" "tipo fora da allowlist" "${GATE[@]}"

fresh; printf '#!/bin/sh\n' > "$B/skills/dump-this/x.sh"
expect_fail "arquivo .sh recusado" "tipo fora da allowlist" "${GATE[@]}"

fresh; chmod +x "$B/README.md"
expect_fail "bit de execução recusado" "arquivo executável" "${GATE[@]}"

fresh; printf 'x\n' > "$B/AGENTS.md"
expect_fail "AGENTS.md recusado" "nome proibido" "${GATE[@]}"

fresh; mkdir -p "$B/hooks"; printf '{}\n' > "$B/hooks/hooks.json"
expect_fail "pasta hooks recusada" "pasta proibida" "${GATE[@]}"

fresh; printf '\nRun python3 sample.py to continue.\n' >> "$B/skills/dump-this/recipes/base.md"
expect_fail "comando python3 recusado" "comando ou execução" "${GATE[@]}"

fresh; printf '\n```bash\nls\n```\n' >> "$B/skills/dump-this/recipes/base.md"
expect_fail "bloco de código recusado" "bloco de código" "${GATE[@]}"

fresh; printf '\nSee https://example.com/x for more.\n' >> "$B/skills/dump-this/recipes/base.md"
expect_fail "endereço fora da lista recusado" "endereço fora da lista permitida" "${GATE[@]}"

fresh; printf '\napi_key = abcdef\n' >> "$B/skills/dump-this/recipes/base.md"
expect_fail "credencial atribuída recusada" "credencial atribuída" "${GATE[@]}"

fresh; printf '\nRead `recipes/missing.md` first.\n' >> "$B/skills/dump-this/recipes/base.md"
expect_fail "referência pendente recusada" "referência sem arquivo" "${GATE[@]}"

fresh; head -c 300000 /dev/zero | tr '\0' 'a' > "$B/skills/dump-this/big.md"
expect_fail "arquivo grande demais recusado" "acima de" "${GATE[@]}"

fresh; sed -i.bak 's/"version": "[^"]*"/"version": "9.9.9"/' "$B/.claude-plugin/plugin.json"; rm -f "$B/.claude-plugin/plugin.json.bak"
expect_fail "versão divergente recusada" "difere de" "${GATE[@]}"

fresh; rm "$B/agents/dump-critic.md"
expect_fail "16 especialistas nativos recusados" "especialistas nativos" "${GATE[@]}"

fresh; rm "$B/skills/dump-this/specialists/dump-composer.md"
expect_fail "16 especialistas portáteis recusados" "especialistas portáteis" "${GATE[@]}"

fresh; python3 - "$B/.claude-plugin/plugin.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["hooks"] = {}
json.dump(d, open(p, "w"))
PY
expect_fail "manifest com hooks recusado" "chaves proibidas" "${GATE[@]}"

fresh; python3 - "$B/skills/dump-this/recipes/mixxed-feel.md" <<'PY'
import sys
p = sys.argv[1]
t = open(p, encoding="utf-8").read().replace("exist only in the full", "exist")
open(p, "w", encoding="utf-8").write(t)
PY
expect_fail "frase honesta removida recusada" "falta a frase" "${GATE[@]}"

fresh; printf '\nextra\n' >> "$B/README.md"
expect_fail "bundle editado à mão acusa drift" "drift:" "${DRIFT[@]}"

echo "community gate: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
