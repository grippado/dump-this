# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Creative Marketplace catalog under `marketplace/`: a versioned manifest of the shipped recipes, style
  directions and style packs, two new maintainer packs (`ledger` and `signal`), and a generated snapshot with
  SHA-256 per file. Published versions are immutable. It is not part of any ZIP or plugin build.
- A read-only MCP server for the catalog in `mcp/`, for Cloudflare Workers: `list_catalog`, `search_catalog`,
  `get_catalog_item` and `recommend_combinations`. Deployed on 2026-12-26 to
  `dump-this-mcp.gripp.link`; no release points to it yet.
- `scripts/build-openai-edition.py`: a separate OpenAI build of the plugin with the optional catalog connection,
  a fallback to the bundled files and review test cases. The other packages are unchanged.
- A separate Wrangler file and script for a temporary debug address of the catalog server, which expires on its
  own, with a CI gate that keeps routes out of the main config and deploys out of CI. Nothing is deployed by it.

## [1.6.1] - 2026-12-24

### Added

- `docs/privacy.md`, `docs/terms.md` and `docs/support.md`, each with a pt-BR pair. Privacy says what the skill
  reads and writes, that by default it sends no copy to the author and has no analytics or telemetry, how the
  full plugin and the Community build differ, and that publishing is optional: when you explicitly choose a
  destination, its operator (you, a third party or the maintainer) receives and processes the page.
  Terms are the MIT License with no added restriction. Support is GitHub Issues, best effort, no personal email.
- `catalog.json`, the single source for the documentation, support, privacy and terms links and the default
  prompts. The Community manifest gets `documentationUrl`, `supportUrl`, `privacyPolicyUrl` and
  `termsOfServiceUrl` from it. The OpenAI package gets `supportURL`, `privacyPolicyURL`, `termsOfServiceURL`
  and up to three `defaultPrompt` entries in `extensions["com.openai"].interface`.
- `scripts/check-policies.py` and `tests/policy-gate.sh` (27 cases, 25 of them negative). They check that every
  link is https under `blob/main` of this repository and resolves to a file with its pt-BR pair, the prompt
  limits, that the pages carry no email or machine path, that the terms add no restriction, and that the
  Python helpers import no network module. `dist-gate` and `check-community` compare the ZIP and the Community
  manifest with the same source.

### Changed

- The READMEs and the Community README link the three pages.

### Compatibility

- The skill, the specialists, the manifests' shape, the plugin id, the marketplaces and the legacy URLs do not
  change. Tags up to `v1.6.0` are unchanged and stay installable.
- The release assets are the same four files. `dump-this.zip` and `dump-this-chatgpt.txt` are unchanged apart
  from the version in the skill metadata; `dump-this-openai.zip` also carries the new listing fields.
- The Claude Code manifest reference says the directory reads the four URL fields at submission and Claude Code
  ignores them at load time. `claude plugin validate` passes on 2.1.358, also with `--strict`.
- Whether the Claude directory or the OpenAI portal accepts these fields and links was not tested here.

## [1.6.0] - 2026-12-24

### Added

- `community/dump-this`, a second and smaller shape of the same skill for the Claude plugin directory: only
  Markdown, JSON and one PNG, with the skill, the 17 specialists in portable and native form, the Mixxed Feel
  library and schema, the Style Pack v1 contract, a README and the MIT license. It is generated from the
  canonical skill by `scripts/build-community.py`, never edited by hand, and `--check` fails if it drifts.
- `scripts/check-community.py` and `tests/community-gate.sh` (20 cases, 19 of them negative) enforce the file
  type allowlist, the size limits, the version parity, the 17 specialists in both forms, the absence of
  commands, code fences, credentials and unlisted hosts, and that every referenced file exists. CI and
  `scripts/release-check.sh` run them, and `scripts/check-version.sh` now also requires the bundle manifest to
  carry the same version.
- `docs/community.md` and its pt-BR pair: what is in the bundle, what differs from the full plugin and why the
  path is permanent.

### Differences from the full plugin, on purpose

- Mixxed Feel in the Community build is prose with choices made inline. The seeded Python sampler and the
  contract validator exist only in the full plugin, so a Community page cannot be reproduced from a seed. The
  bundle says so in its own text.
- Images the user provides are not embedded in the Community build; the page marks where each would go.
- Publishing offers a Claude Artifact, ChatGPT Sites and the HTML file. The `dumps` publisher belongs to the
  full plugin.
- Install one build or the other, not both: they ship the same skill name and the same agents.

### Compatibility

- The full plugin does not change apart from the version: same skill, same specialists, same manifests, same
  plugin id, same marketplaces and legacy URLs. Tags up to `v1.5.1` are unchanged.
- The release assets are the same four files. The Community folder is not part of any ZIP, because the directory
  reads it from the repository at the tag.
- This release makes the Community folder available at a tag. The directory's pre-submission checks accepted the
  folder; whether it is listed is a separate step that this repository does not take.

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
