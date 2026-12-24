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

## Pull requests

- Keep docs in both English and pt-BR in step.
- Do not add credentials, analytics or a hard dependency on any publisher to the skill.
- Conventional Commits with an emoji prefix, in English.
