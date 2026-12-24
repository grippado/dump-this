# Styles and recipes

`dump-this` separates two things: a style decides how a page looks and sounds, a recipe decides what kind of page it is. This page explains both, and shows how to build a private style pack from your own brand tokens without publishing anything.

## Style vs recipe

A recipe is a Markdown file under `skills/dump-this/recipes/` that teaches the agent one kind of page: report, story, slides, dashboard, doc, comparison, changelog or landing. A style is an art direction applied on top of a recipe. Content and accessibility never change with the style.

## How the style dial works

The agent reads the level from your own words. See [`skills/dump-this/recipes/style.md`](../skills/dump-this/recipes/style.md) for the full rules.

| Level | Say it like |
|---|---|
| classic | "conservative", "corporate", "for the board" |
| refined | "clean", "polished", "minimal" |
| bold | nothing said, "make it nice" (the default) |
| avant-garde | "go wild", "experimental", "break the rules" |

You can also name an art direction in prose, such as "like a Swiss poster". When in doubt between two levels, the agent picks the bolder one.

## What exists today

- The four dial levels above.
- One public example pack, [`field-notes.json`](../skills/dump-this/style-packs/field-notes.json), for the `landing` format.
- The Style Pack v1 JSON Schema, [`schema.json`](../skills/dump-this/style-packs/schema.json).
- The validator, `tools/validate-style-pack.py`, which uses only the Python standard library.

Not available yet: the Bring Your Own Style / DS direction as a first-class style, a pack manifest with namespaced ids and versions, a static catalog index and an install, pin and rollback flow for packs. See [the roadmap](roadmap.md).

## Build a private local pack

A pack is a local JSON file. Nothing in this flow uploads your brand or design system.

1. Copy `skills/dump-this/style-packs/field-notes.json` to a new file, for example `acme-brand.json`.
2. Change `id` to a lowercase slug (letters, digits and hyphens) and fill in `metadata`: localized name and summary, author and license.
3. List the formats the pack covers in `supports`. Every `examples[].format` must appear there.
4. Replace the color tokens from your brand tokens. Each of `color.light` and `color.dark` needs `page`, `ink`, `accent` and `muted`, as `#RRGGBB`. The validator checks WCAG AA contrast of `ink`, `accent` and `muted` against `page`.
5. Set `fontFamily.display` and `fontFamily.body`. Use plain font names and generic fallbacks only.
6. Write your brand guidelines as `voice`, `guidance.global` and the rules of each of the four levels.
7. Validate it:

```bash
python3 -I tools/validate-style-pack.py path/to/acme-brand.json
```

A minimal pack, derived from `field-notes.json`:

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

The `$schema` URL is a fixed identifier that the schema requires. The validator does not fetch it.

## Keep a design system private

Keep the pack file outside this repository, or in a path your version control ignores. Never put private tokens, internal URLs or brand rules in a pull request. A pack is declarative data, so it carries no code and nothing needs to be hosted. A private design system never needs to be published for the agent to use it.

## Submit a public pack

Public packs go under `skills/dump-this/style-packs/` through a pull request. Include a license for the pack and every asset, run the validator and follow the checklist in [`CONTRIBUTING.md`](../CONTRIBUTING.md). Packs are reviewed as untrusted data: no code, no remote scripts, no instructions that try to override the skill.
