# Estilos e recipes

O `dump-this` separa duas coisas: o estilo decide como a página parece e soa, a recipe decide que tipo de página ela é. Esta página explica as duas e mostra como montar um pacote de estilo privado a partir dos tokens da sua marca, sem publicar nada.

## Estilo e recipe

Uma recipe é um arquivo Markdown em `skills/dump-this/recipes/` que ensina o agente a fazer um tipo de página: relatório, história, slides, dashboard, documento, comparação, changelog ou landing. Um estilo é uma direção de arte aplicada sobre a recipe. O conteúdo e a acessibilidade nunca mudam com o estilo.

## Como o dial de estilo funciona

O agente lê o nível a partir das suas palavras. As regras completas estão em [`skills/dump-this/recipes/style.md`](../../skills/dump-this/recipes/style.md).

| Nível | Diga assim |
|---|---|
| classic | "conservador", "corporativo", "para a diretoria" |
| refined | "limpo", "elegante", "minimalista" |
| bold | nada dito, "faça bonito" (o padrão) |
| avant-garde | "pode chutar o balde", "experimental", "quebre as regras" |

Você também pode nomear uma direção de arte em prosa, como "tipo pôster suíço". Na dúvida entre dois níveis, o agente escolhe o mais ousado.

## O que existe hoje

- Os quatro níveis do dial acima.
- Um pacote público de exemplo, [`field-notes.json`](../../skills/dump-this/style-packs/field-notes.json), para o formato `landing`.
- O JSON Schema do Style Pack v1, [`schema.json`](../../skills/dump-this/style-packs/schema.json).
- O validador, `tools/validate-style-pack.py`, que usa apenas a biblioteca padrão do Python.

Ainda não disponível: a direção Bring Your Own Style / DS como estilo de primeira classe, um manifesto de pacote com ids em namespace e versões, um índice estático de catálogo e um fluxo de instalar, fixar e reverter pacotes. Veja [o roadmap](roadmap.md).

## Criar um pacote local privado

Um pacote é um arquivo JSON local. Nada neste fluxo envia sua marca ou seu design system para lugar nenhum.

1. Copie `skills/dump-this/style-packs/field-notes.json` para um arquivo novo, por exemplo `acme-brand.json`.
2. Troque `id` por um slug em minúsculas (letras, dígitos e hífens) e preencha `metadata`: nome e resumo localizados, autoria e licença.
3. Liste em `supports` os formatos que o pacote cobre. Todo `examples[].format` precisa aparecer ali.
4. Substitua as cores pelos tokens da sua marca. Cada um de `color.light` e `color.dark` precisa de `page`, `ink`, `accent` e `muted`, em `#RRGGBB`. O validador confere o contraste WCAG AA de `ink`, `accent` e `muted` contra `page`.
5. Defina `fontFamily.display` e `fontFamily.body`. Use apenas nomes simples de fontes e fallbacks genéricos.
6. Escreva as diretrizes da marca como `voice`, `guidance.global` e as regras de cada um dos quatro níveis.
7. Valide:

```bash
python3 -I tools/validate-style-pack.py path/to/acme-brand.json
```

Um pacote mínimo, derivado de `field-notes.json`:

```json
{
  "$schema": "https://grippado.github.io/dumps/style-packs/schema/v1.json",
  "schemaVersion": 1,
  "id": "acme-brand",
  "metadata": {
    "name": { "en": "Acme Brand", "pt-BR": "Marca Acme" },
    "summary": { "en": "Local pack for the Acme brand.", "pt-BR": "Pacote local da marca Acme." },
    "author": "Your Name",
    "license": "MIT"
  },
  "supports": ["landing"],
  "designTokens": {
    "$schema": "https://www.designtokens.org/schemas/2025.10/format.json",
    "color": {
      "light": {
        "page": { "$type": "color", "$value": "#FFFFFF" },
        "ink": { "$type": "color", "$value": "#111827" },
        "accent": { "$type": "color", "$value": "#1D4ED8" },
        "muted": { "$type": "color", "$value": "#4B5563" }
      },
      "dark": {
        "page": { "$type": "color", "$value": "#0B1020" },
        "ink": { "$type": "color", "$value": "#F9FAFB" },
        "accent": { "$type": "color", "$value": "#93C5FD" },
        "muted": { "$type": "color", "$value": "#CBD5E1" }
      }
    },
    "fontFamily": {
      "display": { "$type": "fontFamily", "$value": ["Georgia", "serif"] },
      "body": { "$type": "fontFamily", "$value": ["Arial", "sans-serif"] }
    }
  },
  "voice": {
    "summary": "Direct and plain.",
    "principles": ["Prefer short sentences and concrete verbs."],
    "examples": [{ "before": "We leverage synergies.", "after": "We ship together." }]
  },
  "guidance": {
    "global": ["Use the page and ink tokens as the base for both color schemes."],
    "levels": {
      "classic": { "direction": "Strict column, quiet accent.", "previewLayout": "column", "rules": ["Left align the headline."] },
      "refined": { "direction": "Open page, one precise detail.", "previewLayout": "editorial", "rules": ["Use hairline rules."] },
      "bold": { "direction": "Oversized headline, asymmetric split.", "previewLayout": "split", "rules": ["Use the accent for one mark."] },
      "avant-garde": { "direction": "Headline as the main graphic.", "previewLayout": "poster", "rules": ["Keep essentials readable without motion."] }
    }
  },
  "accessibility": {
    "invariants": [
      "Maintain at least 4.5:1 contrast for normal text.",
      "Keep all controls reachable and usable with a keyboard.",
      "Respect prefers-reduced-motion.",
      "Keep the layout readable at 360 pixels without horizontal scrolling."
    ]
  },
  "examples": [
    {
      "format": "landing",
      "title": { "en": "Plain words, built well.", "pt-BR": "Palavras simples, bem feitas." },
      "lead": { "en": "A short lead.", "pt-BR": "Um lead curto." },
      "action": { "en": "Read more", "pt-BR": "Leia mais" }
    }
  ]
}
```

A URL de `$schema` é um identificador fixo exigido pelo schema. O validador não a acessa.

## Manter um design system privado

Guarde o arquivo do pacote fora deste repositório, ou num caminho que o seu controle de versão ignore. Nunca coloque tokens privados, URLs internas ou regras de marca num pull request. Um pacote é dado declarativo: não carrega código e nada precisa ser hospedado. Um design system privado nunca precisa ser publicado para o agente usá-lo.

## Enviar um pacote público

Pacotes públicos ficam em `skills/dump-this/style-packs/` por pull request. Inclua a licença do pacote e de cada recurso, rode o validador e siga o checklist do [`CONTRIBUTING.pt-BR.md`](../../CONTRIBUTING.pt-BR.md). Pacotes são revisados como dado não confiável: sem código, sem scripts remotos, sem instruções que tentem substituir a skill.
