#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-dist-gate.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok   $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL $1"; }
check() { local l="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$l"; else bad "$l"; fi; }
refuse() { local l="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$l"; else ok "$l"; fi; }

bash "$REPO/scripts/build-dist.sh" "$WORK/a" >/dev/null
bash "$REPO/scripts/build-dist.sh" "$WORK/b" >/dev/null
check "build reprodutível" diff "$WORK/a/SHA256SUMS" "$WORK/b/SHA256SUMS"
check "SHA256SUMS confere" bash -c "cd '$WORK/a' && shasum -a 256 -c SHA256SUMS"

mkdir -p "$WORK/cai" "$WORK/oai"
unzip -q "$WORK/a/dump-this.zip" -d "$WORK/cai"
unzip -q "$WORK/a/dump-this-openai.zip" -d "$WORK/oai"
check "claude.ai: SKILL.md em dump-this/" test -f "$WORK/cai/dump-this/SKILL.md"
check "claude.ai: sem plugin.json" test ! -e "$WORK/cai/plugin.json"
check "openai: plugin.json na raiz" test -f "$WORK/oai/plugin.json"
check "openai: skills/dump-this/SKILL.md" test -f "$WORK/oai/skills/dump-this/SKILL.md"
check "openai: ícone e LICENSE" test -f "$WORK/oai/assets/icon.png" -a -f "$WORK/oai/LICENSE"
refuse "openai: sem .mcp.json, hooks nem apps" bash -c "ls -a '$WORK/oai' | grep -E '^(\.mcp\.json|hooks|\.app\.json|apps)$'"
refuse "zips sem .DS_Store nem __MACOSX" bash -c "unzip -l '$WORK/a/dump-this.zip' '$WORK/a/dump-this-openai.zip' | grep -E 'DS_Store|__MACOSX'"
check "shortDescription até 30 caracteres" python3 -I -c "import json,sys;sys.exit(0 if len(json.load(open('$WORK/oai/plugin.json'))['extensions']['com.openai']['interface']['shortDescription'])<=30 else 1)"
check "openai: URLs de suporte, privacidade e termos e defaultPrompt iguais ao catalog.json" python3 -I -c "
import json,sys
i=json.load(open('$WORK/oai/plugin.json'))['extensions']['com.openai']['interface']
c=json.load(open('$REPO/catalog.json'))
ok=(i.get('supportURL')==c['supportUrl'] and i.get('privacyPolicyURL')==c['privacyPolicyUrl'] and i.get('termsOfServiceURL')==c['termsOfServiceUrl'] and i.get('defaultPrompt')==c['defaultPrompt'])
ok=ok and len(i['defaultPrompt'])<=3 and all(len(p)<=128 for p in i['defaultPrompt']) and all(len(i[k])<=1024 and i[k].startswith('https://') for k in ('supportURL','privacyPolicyURL','termsOfServiceURL','websiteURL'))
sys.exit(0 if ok else 1)"
check "openai: mesmas URLs do manifest Community" python3 -I -c "
import json,sys
i=json.load(open('$WORK/oai/plugin.json'))['extensions']['com.openai']['interface']
m=json.load(open('$REPO/community/dump-this/.claude-plugin/plugin.json'))
sys.exit(0 if (i['supportURL'],i['privacyPolicyURL'],i['termsOfServiceURL'])==(m['supportUrl'],m['privacyPolicyUrl'],m['termsOfServiceUrl']) else 1)"
refuse "openai: sem campo skills nem mcpServers" grep -E '"(skills|mcpServers)"' "$WORK/oai/plugin.json"
check "ícone PNG 512x512" python3 -I -c "
import struct,sys
d=open('$WORK/oai/assets/icon.png','rb').read()
sys.exit(0 if d[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',d[16:24])==(512,512) else 1)"
check "SKILL.md dos zips == repo" diff -r "$REPO/skills/dump-this" "$WORK/cai/dump-this"
check "instruções ChatGPT == repo" diff "$REPO/chatgpt/instructions.md" "$WORK/a/dump-this-chatgpt.txt"

echo "resultado: $pass ok, $fail falhas"
[[ "$fail" -eq 0 ]]
