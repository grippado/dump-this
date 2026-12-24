#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$REPO/dist}"
VERSION="$(python3 -I -c "import json;print(json.load(open('$REPO/plugin.json'))['version'])")"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/dump-this-dist.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

rm -rf "$OUT"
mkdir -p "$OUT"

stamp() { find "$1" -exec touch -t 202001010000 {} +; }
zipdir() { (cd "$1" && find "${@:3}" -type f | LC_ALL=C sort | zip -q -X -@ "$2"); }

mkdir -p "$STAGE/claudeai"
cp -R "$REPO/skills/dump-this" "$STAGE/claudeai/dump-this"
stamp "$STAGE/claudeai"
zipdir "$STAGE/claudeai" "$OUT/dump-this.zip" dump-this

mkdir -p "$STAGE/openai/skills" "$STAGE/openai/assets"
cp -R "$REPO/skills/dump-this" "$STAGE/openai/skills/dump-this"
cp "$REPO/assets/icon.png" "$STAGE/openai/assets/icon.png"
cp "$REPO/LICENSE" "$STAGE/openai/LICENSE"
python3 -I - "$REPO/plugin.json" "$STAGE/openai/plugin.json" "$REPO/catalog.json" <<'PYEOF'
import json
import sys

src, dst, cat = sys.argv[1], sys.argv[2], sys.argv[3]
d = json.load(open(src, encoding="utf-8"))
c = json.load(open(cat, encoding="utf-8"))
d["extensions"] = {"com.openai": {"interface": {
    "displayName": "dump-this",
    "shortDescription": "Request to polished HTML page",
    "longDescription": d["description"],
    "developerName": d["author"]["name"],
    "category": "Productivity",
    "websiteURL": d["homepage"],
    "supportURL": c["supportUrl"],
    "privacyPolicyURL": c["privacyPolicyUrl"],
    "termsOfServiceURL": c["termsOfServiceUrl"],
    "defaultPrompt": c["defaultPrompt"],
    "composerIcon": "./assets/icon.png",
    "logo": "./assets/icon.png",
    "capabilities": [],
}}}
json.dump(d, open(dst, "w", encoding="utf-8"), indent=2, ensure_ascii=False)
open(dst, "a").write("\n")
PYEOF
stamp "$STAGE/openai"
zipdir "$STAGE/openai" "$OUT/dump-this-openai.zip" plugin.json LICENSE skills assets

cp "$REPO/chatgpt/instructions.md" "$OUT/dump-this-chatgpt.txt"
(cd "$OUT" && shasum -a 256 dump-this.zip dump-this-openai.zip dump-this-chatgpt.txt > SHA256SUMS)
echo "dist $VERSION em $OUT"
