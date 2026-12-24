# Contributing

`dump-this` is a skill: Markdown recipes, a few JSON manifests and a style pack validator. There is
no build step.

## Layout

| Path | What it is |
|---|---|
| `skills/dump-this/` | The skill: `SKILL.md`, `recipes/`, `style-packs/` |
| `.claude-plugin/` | Claude Code plugin manifest and the `dump-this` marketplace |
| `plugin.json`, `.agents/plugins/` | Codex plugin manifest and marketplace |
| `commands/` | Legacy `/dump-this` command |
| `chatgpt/` | Compact instructions for a custom GPT or Project |
| `tools/validate-style-pack.py` | Style Pack v1 validator (Python standard library only) |
| `scripts/`, `tests/` | Version gate and isolated install tests |
| `site/`, `docs/` | Landing pages and docs, English and pt-BR |

## Changing the skill

1. Edit the files under `skills/dump-this/`.
2. Bump the version everywhere it appears: `plugin.json`, the `SKILL.md` frontmatter and the two
   places in `site/skill/index.html`. `scripts/check-version.sh` fails when they differ.
3. Run the checks:

```bash
bash scripts/check-version.sh
```

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

```bash
bash tests/version-gate.sh
```

4. To prove the install and upgrade paths on throwaway profiles, run `tests/install-sandbox.sh`. It
   never touches your real `~/.claude` or `~/.codex`, and it needs the `claude` and `codex` CLIs.

```bash
bash tests/install-sandbox.sh all --from v1.3.0 --to HEAD
```

## Contribute a style pack

A pack is a single JSON file. It is untrusted declarative data: tokens, voice and rules only. No
code, no remote scripts, no URLs to fetch at run time. A license is required, for the pack and for
every bundled asset.

1. Copy `skills/dump-this/style-packs/field-notes.json` to a new file and change `id`, `metadata`
   and `examples`.
2. Edit the design tokens and the brand guidelines locally.
3. Run the validator:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

4. Open a pull request. Public packs go under `skills/dump-this/style-packs/`. A private design
   system stays on your machine and is never submitted.

The full walkthrough is in [`docs/styles-and-recipes.md`](docs/styles-and-recipes.md).

## Contribute a recipe

A recipe is one Markdown file under `skills/dump-this/recipes/`. It tells the agent how to make one
kind of page. A recipe must say when it applies, the structure of the page, what to never do, and the
accessibility floor it shares with `base.md` (contrast, keyboard, 360px, reduced motion). It must not
contain credentials, personal hosts or a dependency on any publisher.

## Curated catalog

Today the catalog is the set of files in this repository, reviewed by pull request. A separate static
catalog index is on the roadmap and does not exist yet. See [`docs/roadmap.md`](docs/roadmap.md).

## Pull requests

- Keep docs in both English and pt-BR in step.
- Do not add credentials, analytics or a hard dependency on any publisher to the skill.
- Conventional Commits with an emoji prefix, in English.

### Checklist

Run these before opening the pull request:

```bash
bash scripts/check-version.sh
```

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

```bash
python3 -I scripts/check-guardrails.py
```

```bash
python3 -I scripts/check-docs-parity.py
```

```bash
bash tests/sample-page-gate.sh
```

```bash
shellcheck -S warning -x scripts/*.sh tests/*.sh
```
