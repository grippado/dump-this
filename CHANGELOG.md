# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Nothing yet.

## [1.5.1] - 2026-12-24

### Fixed

- The Claude manifests now carry the SemVer. `.claude-plugin/plugin.json` and `plugins[0].version` in
  `.claude-plugin/marketplace.json` both say the same version as `plugin.json` and the skill, so Claude can show
  the declared version. The claude.ai interface itself was not validated with an isolated upload; Claude Code
  records and lists 1.5.1 in a throwaway profile. `scripts/check-version.sh` requires all five places to agree, and
  `tests/version-gate.sh` fails on a divergent or missing version in either Claude manifest, and on a version
  pinned in the Codex marketplace.

### Compatibility

- No change to the plugin id, the marketplaces or the legacy URLs. Tags up to `v1.5.0` are unchanged.
- Claude Code now updates this plugin by version instead of by commit, so a change that reaches users needs a bump.

## [1.5.0] - 2026-12-24

### Added

- Mixxed Feel in the skill: `recipes/mixxed-feel.md`, a seeded sampler (`mixxed-feel/sample.py`) and its
  library. Desired feelings, content type, intensity and an automatic or expressed choice give a reproducible
  set of design choices within fixed limits for contrast, keyboard, 360px and reduced motion. An explicit
  style is never varied unless the user asks for an overlay.
- Not in the ChatGPT instructions text, which has no room under its 8,000 character limit.

- Specialists shipped with the skill: 8 recipe, 6 style, and a Director, Composer and Critic for Mixxed Feel.
  Portable files in `skills/dump-this/specialists/` (both ZIPs carry them) and read-only Claude Code agents in
  `agents/`, from one source. `recipes/specialists.md` sets three routes: by default the skill reads the recipe and style guides inline
  with no subagent; the specialists route runs them as subagents when asked for by name; the creative route
  (Mixxed Feel, overlay, named feelings, creative direction) adds the sampler, Director, Composer and Critic,
  with an inline fallback where the harness has no subagents. The ArtDirection v1 validator and schema ship in the
  skill. Specialists cannot start agents, run commands, fetch the web or publish.

### Compatibility

- No change to the marketplaces, the plugin id or the legacy URLs.
- By default a dump adds two short file reads (the recipe and style guides) and starts no subagent.
- The Claude Code agents come with the plugin. The ZIPs carry the same specialists as portable files, and the
  ChatGPT instructions text is unchanged (7,994 characters).
- This release exists as a version bump so the Codex plugin cache refreshes.
- Upgrade and rollback from 1.3.0, 1.4.0 and 1.4.1 are covered by `scripts/release-check.sh`.
- The landing and its Marketplace card still show Mixxed Feel as roadmap until this release is published.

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
