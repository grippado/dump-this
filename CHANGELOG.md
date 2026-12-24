# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Nothing yet. The ArtDirection contract and the seeded Mixxed Feel sampler are prototypes outside the
skill, in an open draft pull request, and are not part of 1.4.1.

## [1.4.1] - 2026-12-24

### Fixed

- The skill keeps the images the user provides (LAB-523, ported from grippado/dumps#43): new
  `recipes/images.md`, a short rule in the skill and the ChatGPT instructions, and the connector
  adapter no longer tells the model to prefer inline SVG over photos.
- `chatgpt/instructions.md` is back under 8,000 characters (it was 8,185 in 1.4.0) and a gate keeps
  it there.

### Compatibility

- No change to the marketplaces, the plugin id or the legacy URLs.
- This release exists so Codex users receive the fix: the Codex plugin cache is keyed by the plugin version
  and does not refresh without a bump.
- Upgrade and rollback between 1.4.0 and 1.4.1 are covered by `scripts/release-check.sh`.

## [1.4.0] - 2026-12-24

First release of the standalone repository. The skill tree is the one of 1.3.0 plus the neutral
publisher adapters; the baseline `v1.3.0` is identical to the one in `grippado/dumps`.

### Added

- Standalone repository for the skill, with its own plugin manifests and marketplaces.
- Publisher-neutral skill with adapters: publishing is an optional step that offers only what the
  current harness can do.
- No server, MCP, credential or telemetry is required. The only output is HTML.
- Claude Code and Codex marketplaces (`dump-this@dump-this`).
- claude.ai ZIP package.
- OpenAI skills-only ZIP package.
- ChatGPT instructions in `chatgpt/instructions.md`.
- Landing page and GitHub Pages site, in English and pt-BR.
- Contributor guides for style packs and recipes, and the post-release roadmap.
- Marketplace page with the current styles and recipes, and a fictional sample page.
- `scripts/release-check.sh` and a manual release guide in `docs/release.md`.

### Compatibility

- `dump-this@dumps` keeps working and updates through its own marketplace.
- Legacy URLs and distribution routes are kept.
- Compatibility is kept for at least 2 releases and 60 days, whichever is longer.
- New installs should use `dump-this@dump-this`. Do not keep both enabled.

### Not included

- Mixxed Feel, Bring Your Own Style and the creative direction specialists are roadmap items.
- Image preservation (LAB-523) is a later improvement, ported separately after this release.
