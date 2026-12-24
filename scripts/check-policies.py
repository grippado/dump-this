#!/usr/bin/env python3
import ast
import json
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
BASE = "https://github.com/grippado/dump-this/blob/main/"
KEYS = {"documentationUrl", "supportUrl", "privacyPolicyUrl", "termsOfServiceUrl", "defaultPrompt"}
POLICY_PAGES = {"supportUrl": "docs/support.md", "privacyPolicyUrl": "docs/privacy.md", "termsOfServiceUrl": "docs/terms.md"}
NETWORK = {"socket", "urllib", "http", "requests", "ssl", "ftplib", "smtplib", "subprocess", "asyncio", "xmlrpc", "telnetlib", "httpx", "aiohttp"}
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[A-Za-z]{2,}")
LOCAL_PATH = re.compile(r"/Users/|/home/[a-z]|/private/")


def main() -> int:
    errors = []
    path = ROOT / "catalog.json"
    if not path.is_file():
        print("policies: catalog.json ausente", file=sys.stderr)
        return 1
    try:
        catalog = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        print(f"policies: catalog.json inválido: {e}", file=sys.stderr)
        return 1
    if set(catalog) != KEYS:
        errors.append(f"catalog.json: chaves {sorted(set(catalog) ^ KEYS)} fora do esperado")
    for key in sorted(KEYS - {"defaultPrompt"}):
        url = catalog.get(key)
        if not isinstance(url, str) or not url.startswith(BASE):
            errors.append(f"catalog.json: {key} deve começar com {BASE}")
            continue
        if len(url) > 1024 or re.search(r"[?#@\s]", url[len("https://"):]):
            errors.append(f"catalog.json: {key} tem comprimento, credencial, query ou fragmento inválidos")
            continue
        rel = url[len(BASE):]
        if not (ROOT / rel).is_file():
            errors.append(f"catalog.json: {key} aponta para {rel}, que não existe")
        elif rel.startswith("docs/") and not (ROOT / "docs" / "pt-BR" / Path(rel).name).is_file():
            errors.append(f"catalog.json: {key} não tem o par em docs/pt-BR/{Path(rel).name}")
    for key, rel in POLICY_PAGES.items():
        if catalog.get(key) != BASE + rel:
            errors.append(f"catalog.json: {key} deve ser {BASE + rel}")
    prompts = catalog.get("defaultPrompt")
    if not isinstance(prompts, list) or not 1 <= len(prompts) <= 3:
        errors.append("catalog.json: defaultPrompt deve ter de 1 a 3 itens")
    else:
        if len(set(prompts)) != len(prompts):
            errors.append("catalog.json: defaultPrompt tem itens repetidos")
        for p in prompts:
            if not isinstance(p, str) or not p.strip() or len(p) > 128 or "@" in p:
                errors.append(f"catalog.json: defaultPrompt inválido ({str(p)[:40]!r}): vazio, acima de 128 caracteres ou com @")
    pages = [ROOT / "docs" / n for n in ("privacy.md", "terms.md", "support.md")] + [ROOT / "docs" / "pt-BR" / n for n in ("privacy.md", "terms.md", "support.md")]
    for page in pages:
        if not page.is_file():
            errors.append(f"{page.relative_to(ROOT)}: ausente")
            continue
        text = page.read_text(encoding="utf-8")
        if EMAIL.search(text):
            errors.append(f"{page.relative_to(ROOT)}: contém um endereço de email")
        if LOCAL_PATH.search(text):
            errors.append(f"{page.relative_to(ROOT)}: contém caminho de máquina")
        if re.search(r"[\u2014\u2013]", text):
            errors.append(f"{page.relative_to(ROOT)}: contém travessão")
    terms = ROOT / "docs" / "terms.md"
    if terms.is_file():
        t = terms.read_text(encoding="utf-8")
        if "MIT License" not in t or "../LICENSE" not in t or "no restriction" not in t:
            errors.append("docs/terms.md: deve apontar para a Licença MIT e dizer que não acrescenta restrição")
    privacy = ROOT / "docs" / "privacy.md"
    if privacy.is_file() and "does not collect data" not in privacy.read_text(encoding="utf-8"):
        errors.append("docs/privacy.md: perdeu a declaração de que o dump-this não coleta dados")
    operator_rules = {
        "docs/privacy.md": (
            ("explicitly choose", "operator of that destination", "maintainer", "ambiguous request", "sends nothing to any external service", "when the host is Claude", "when the host is ChatGPT"),
            ("does not receive a copy", "that you operate", "receives none of"),
        ),
        "docs/pt-BR/privacy.md": (
            ("de forma explícita", "operador desse destino", "mantenedor", "pedido ambíguo", "não envia nada a nenhum serviço externo", "quando o host é o Claude", "quando o host é o ChatGPT"),
            ("não recebe cópia", "que você opera", "não recebe seus"),
        ),
    }
    for rel, (required, forbidden) in operator_rules.items():
        page = ROOT / rel
        if not page.is_file():
            continue
        text = page.read_text(encoding="utf-8")
        for needle in required:
            if needle not in text:
                errors.append(f"{rel}: falta a precisão sobre destino e operador: {needle}")
        for needle in forbidden:
            if needle in text:
                errors.append(f"{rel}: afirmação absoluta que não vale quando o operador do destino é o mantenedor: {needle}")
    for helper in sorted((ROOT / "skills" / "dump-this").rglob("*.py")):
        mods = set()
        for node in ast.walk(ast.parse(helper.read_text(encoding="utf-8"))):
            if isinstance(node, ast.Import):
                mods |= {a.name.split(".")[0] for a in node.names}
            elif isinstance(node, ast.ImportFrom) and node.module:
                mods.add(node.module.split(".")[0])
        bad = sorted(mods & NETWORK)
        if bad:
            errors.append(f"{helper.relative_to(ROOT)}: importa módulo de rede ou processo {bad}, o que a página de privacidade diz não acontecer")
    for readme in (ROOT / "README.md", ROOT / "README.pt-BR.md"):
        if readme.is_file() and not all(n in readme.read_text(encoding="utf-8") for n in ("privacy.md", "terms.md", "support.md")):
            errors.append(f"{readme.name}: deve linkar privacidade, termos e suporte")
    if errors:
        for e in errors:
            print(f"policies: {e}", file=sys.stderr)
        return 1
    print("policies: catalog.json, 6 páginas e helpers sem rede conferem")
    return 0


if __name__ == "__main__":
    sys.exit(main())
