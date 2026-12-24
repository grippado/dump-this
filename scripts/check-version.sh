#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail=0
miss() { echo "version: $*" >&2; fail=1; }

v="$(jq -r .version plugin.json)"
[[ -n "$v" && "$v" != null ]] || { echo "version: plugin.json sem version" >&2; exit 1; }
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || miss "plugin.json version '$v' não é semver"

grep -qxF "  version: \"$v\"" skills/dump-this/SKILL.md || miss "SKILL.md metadata.version difere de $v"
grep -qF "<span>Version $v</span>" site/skill/index.html || miss "site/skill/index.html sem '<span>Version $v</span>'"
grep -qF "<span class=\"mono\">v$v</span>" site/skill/index.html || miss "site/skill/index.html sem 'v$v' no bloco claude.ai"

[[ "$(jq -r '.version // empty' .claude-plugin/plugin.json)" == "$v" ]] || miss ".claude-plugin/plugin.json version difere de $v"
[[ "$(jq -r '.plugins[0].version // empty' .claude-plugin/marketplace.json)" == "$v" ]] || miss ".claude-plugin/marketplace.json plugins[0].version difere de $v"
[[ "$(jq -r '.version // empty' community/dump-this/.claude-plugin/plugin.json)" == "$v" ]] || miss "community/dump-this/.claude-plugin/plugin.json version difere de $v"
[[ -z "$(jq -r '.plugins[0].version // empty' .agents/plugins/marketplace.json)" ]] || miss ".agents/plugins/marketplace.json não deve fixar version (o Codex lê plugin.json)"

for m in .claude-plugin/marketplace.json .agents/plugins/marketplace.json; do
  n="$(jq -r '.plugins[].name' "$m" | sort -u | tr '\n' ' ')"
  [[ "$n" == "dump-this " ]] || miss "$m lista plugins inesperados: $n"
done

[[ "$fail" -eq 0 ]] && echo "version: $v consistente"
exit "$fail"
