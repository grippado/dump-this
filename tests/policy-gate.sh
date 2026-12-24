#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-pgate.XXXXXX")"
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

POLICY=(python3 -I "$WORK/r/scripts/check-policies.py" "$WORK/r")
COMMUNITY=(python3 -I "$WORK/r/scripts/check-community.py" "$WORK/r")
jqset() { jq "$1" "$WORK/r/catalog.json" > "$WORK/c.tmp" && mv "$WORK/c.tmp" "$WORK/r/catalog.json"; }

fresh
expect_pass "catalog, páginas e helpers íntegros passam" "${POLICY[@]}"
expect_pass "manifest Community íntegro passa" "${COMMUNITY[@]}"

fresh
jqset '.privacyPolicyUrl="http://github.com/grippado/dump-this/blob/main/docs/privacy.md"'
expect_fail "privacidade sem https falha" "privacyPolicyUrl deve começar com" "${POLICY[@]}"

fresh
jqset '.termsOfServiceUrl="https://github.com/grippado/dump-this/blob/feature/docs/terms.md"'
expect_fail "link fora de blob/main falha" "termsOfServiceUrl deve começar com" "${POLICY[@]}"

fresh
jqset '.supportUrl="https://github.com/grippado/dump-this/blob/main/docs/help.md"'
expect_fail "link para página inexistente falha" "supportUrl aponta para docs/help.md, que não existe" "${POLICY[@]}"

fresh
jqset '.documentationUrl="https://example.com/docs"'
expect_fail "documentação em outro domínio falha" "documentationUrl deve começar com" "${POLICY[@]}"

fresh
jqset '.defaultPrompt += ["extra um", "extra dois"]'
expect_fail "mais de 3 defaultPrompt falha" "defaultPrompt deve ter de 1 a 3 itens" "${POLICY[@]}"

fresh
jqset '.defaultPrompt[0]="'"$(printf 'x%.0s' $(seq 1 129))"'"'
expect_fail "defaultPrompt acima de 128 caracteres falha" "defaultPrompt inválido" "${POLICY[@]}"

fresh
jqset '.defaultPrompt[0]="Ask @someone to review"'
expect_fail "defaultPrompt com @mention falha" "defaultPrompt inválido" "${POLICY[@]}"

fresh
jqset '.defaultPrompt[1]=.defaultPrompt[0]'
expect_fail "defaultPrompt repetido falha" "itens repetidos" "${POLICY[@]}"

fresh
jqset '.extra="x"'
expect_fail "chave extra no catálogo falha" "fora do esperado" "${POLICY[@]}"

fresh
rm "$WORK/r/docs/pt-BR/privacy.md"
expect_fail "página sem par pt-BR falha" "não tem o par em docs/pt-BR/privacy.md" "${POLICY[@]}"

fresh
printf '\nContato: alguem@example.com\n' >> "$WORK/r/docs/support.md"
expect_fail "email numa página falha" "contém um endereço de email" "${POLICY[@]}"

fresh
printf '\nVeja /Users/fulano/projeto\n' >> "$WORK/r/docs/privacy.md"
expect_fail "caminho de máquina numa página falha" "contém caminho de máquina" "${POLICY[@]}"

fresh
sed -i.bak 's/no restriction/a small restriction/' "$WORK/r/docs/terms.md" && rm "$WORK/r/docs/terms.md.bak"
expect_fail "termos que deixam de dizer sem restrição falham" "deve apontar para a Licença MIT" "${POLICY[@]}"

fresh
sed -i.bak 's/does not collect data/collects some data/' "$WORK/r/docs/privacy.md" && rm "$WORK/r/docs/privacy.md.bak"
expect_fail "privacidade que perde a declaração falha" "perdeu a declaração" "${POLICY[@]}"

fresh
printf '\nThe author does not receive a copy.\n' >> "$WORK/r/docs/privacy.md"
expect_fail "privacidade EN com afirmação absoluta de cópia falha" "afirmação absoluta" "${POLICY[@]}"

fresh
printf '\nO autor não recebe cópia.\n' >> "$WORK/r/docs/pt-BR/privacy.md"
expect_fail "privacidade PT com afirmação absoluta de cópia falha" "afirmação absoluta" "${POLICY[@]}"

fresh
sed -i.bak 's/the maintainer/the author/g' "$WORK/r/docs/privacy.md" && rm "$WORK/r/docs/privacy.md.bak"
expect_fail "privacidade EN sem o mantenedor como operador falha" "falta a precisão sobre destino e operador" "${POLICY[@]}"

fresh
sed -i.bak 's/o mantenedor/o autor/g; s/mantenedor/autor/g' "$WORK/r/docs/pt-BR/privacy.md" && rm "$WORK/r/docs/pt-BR/privacy.md.bak"
expect_fail "privacidade PT sem o mantenedor como operador falha" "falta a precisão sobre destino e operador" "${POLICY[@]}"

fresh
sed -i.bak 's/sends nothing to any external service/may send pages to external services/' "$WORK/r/docs/privacy.md" && rm "$WORK/r/docs/privacy.md.bak"
expect_fail "privacidade sem a declaração do Community falha" "sends nothing to any external service" "${POLICY[@]}"

fresh
sed -i.bak 's/when the host is Claude/always/' "$WORK/r/docs/privacy.md" && rm "$WORK/r/docs/privacy.md.bak"
expect_fail "privacidade sem Artifact restrito ao host Claude falha" "when the host is Claude" "${POLICY[@]}"

fresh
printf 'import urllib.request\n' >> "$WORK/r/skills/dump-this/mixxed-feel/sample.py"
expect_fail "helper Python que importa rede falha" "importa módulo de rede" "${POLICY[@]}"

fresh
python3 -I - "$WORK/r" <<'PY'
import json, sys
p = sys.argv[1] + "/community/dump-this/.claude-plugin/plugin.json"
d = json.load(open(p))
del d["privacyPolicyUrl"]
json.dump(d, open(p, "w"), indent=2)
PY
expect_fail "Community sem privacyPolicyUrl falha" "privacyPolicyUrl ausente ou sem https" "${COMMUNITY[@]}"

fresh
python3 -I - "$WORK/r" <<'PY'
import json, sys
p = sys.argv[1] + "/community/dump-this/.claude-plugin/plugin.json"
d = json.load(open(p))
d["supportUrl"] = "https://github.com/grippado/dump-this/issues"
json.dump(d, open(p, "w"), indent=2)
PY
expect_fail "Community com URL diferente do catálogo falha" "supportUrl difere de catalog.json" "${COMMUNITY[@]}"

fresh
python3 -I - "$WORK/r" <<'PY'
import json, sys
p = sys.argv[1] + "/community/dump-this/.claude-plugin/plugin.json"
d = json.load(open(p))
d["privacyPolicyUrl"] = "http://github.com/grippado/dump-this/blob/main/docs/privacy.md"
json.dump(d, open(p, "w"), indent=2)
PY
expect_fail "Community com URL sem https falha" "privacyPolicyUrl ausente ou sem https" "${COMMUNITY[@]}"

fresh
sed -i.bak 's/privacy.md/p.md/g; s/terms.md/t.md/g; s/support.md/s.md/g' "$WORK/r/README.md" && rm "$WORK/r/README.md.bak"
expect_fail "README sem os links de política falha" "README.md: deve linkar privacidade" "${POLICY[@]}"

echo "resultado: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
