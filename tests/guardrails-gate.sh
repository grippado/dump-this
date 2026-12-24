#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-guard.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
fresh() {
  rm -rf "$WORK/r"
  mkdir -p "$WORK/r"
  tar --exclude=.git -cf - -C "$REPO" . | tar -xf - -C "$WORK/r"
}
run_gate() { python3 -I "$WORK/r/scripts/check-guardrails.py" "$WORK/r"; }
expect_pass() {
  if run_gate >"$WORK/out" 2>&1; then pass=$((pass + 1)); echo "  ok   $1"; else fail=$((fail + 1)); echo "  FAIL $1"; sed 's/^/       /' "$WORK/out"; fi
}
expect_fail() {
  local label="$1" needle="$2" rc=0
  run_gate >"$WORK/out" 2>&1 || rc=$?
  if [[ "$rc" -eq 1 ]] && grep -qF -- "$needle" "$WORK/out"; then pass=$((pass + 1)); echo "  ok   $label"; else fail=$((fail + 1)); echo "  FAIL $label (rc=$rc, esperado: $needle)"; sed 's/^/       /' "$WORK/out"; fi
}
append() { printf '\n%s\n' "$2" >> "$WORK/r/$1"; }

fresh
expect_pass "repo íntegro passa"

fresh
python3 -I - "$WORK/r/skills/dump-this/recipes/enterprise.md" <<'PYEOF'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(s.replace("A hidden or unlisted page is not access control", "A hidden page is fine"))
PYEOF
expect_fail "remover a regra de página oculta falha" "falta a regra 'A hidden or unlisted page is not access control'"

fresh
python3 -I - "$WORK/r/chatgpt/instructions.md" <<'PYEOF'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(s.replace("Wait for the answer before publishing", "Publish right away"))
PYEOF
expect_fail "instruções do ChatGPT sem a espera falham" "chatgpt/instructions.md: falta a regra 'Wait for the answer before publishing'"

fresh
append skills/dump-this/SKILL.md "Publish with dumps by default."
expect_fail "dumps como padrão no núcleo falha" "SKILL.md: menção a dumps fora de publishers/"

fresh
personal_host="dumps.gripp"
append skills/dump-this/recipes/doc.md "Send it to ${personal_host}.link."
expect_fail "host pessoal falha" "host pessoal"

fresh
append skills/dump-this/recipes/report.md "Contact me at someone@example.com."
expect_fail "e-mail falha" "e-mail"

fresh
append skills/dump-this/recipes/landing.md "<script>gtag('config','x')</script>"
expect_fail "analytics falha" "analytics"

fresh
append skills/dump-this/recipes/story.md "Run violeet-link artifact."
expect_fail "tooling pessoal falha" "tooling pessoal"

fresh
append skills/dump-this/publishers/dumps-cli.md "Adapter text that mentions dumps is allowed."
expect_pass "dumps dentro de publishers/ é permitido"

fresh
append chatgpt/instructions.md "$(python3 -I -c 'print("x" * 200)')"
expect_fail "instruções do ChatGPT acima de 8000 falham" "acima do limite de 8000"

echo "resultado: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
