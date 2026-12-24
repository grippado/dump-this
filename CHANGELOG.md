# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Targets 1.4.0. No release date is set.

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

### Compatibility

- `dump-this@dumps` keeps working and updates through its own marketplace.
- Legacy URLs and distribution routes are kept.
- Compatibility is kept for at least 2 releases and 60 days, whichever is longer.
- New installs should use `dump-this@dump-this`. Do not keep both enabled.
