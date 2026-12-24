# Community bundle

`community/dump-this/` is a second, smaller shape of the same skill, made for the Claude plugin
directory. The directory scans submissions and refuses scripts, HTML, hooks and any instruction to
download or run code, so the full repository cannot be submitted as it is. This folder can.

It is generated, never written by hand. `scripts/build-community.py` reads the canonical skill and
the 17 specialists, copies them by allowlist and applies a short list of exact text replacements.
If a canonical file changes under a replacement, the build fails instead of guessing. CI and
`scripts/release-check.sh` run `scripts/build-community.py --check`, so the folder cannot drift from
the source and there is no second copy to maintain.

## What is in it

- `README.md`, `LICENSE` (MIT) and a SemVer manifest at `.claude-plugin/plugin.json` with the same
  version as the root. The manifest also lists the documentation, support, privacy policy and terms of
  service URLs the directory reads, taken from `catalog.json`; each points at a page in this repository.
- The skill, its recipes, the style guide, the Style Pack v1 contract and the example pack.
- The 17 specialists, in the portable form beside the skill and as native Claude Code subagents.
- The Mixxed Feel library and schema.
- The icon.

Only Markdown, JSON and PNG are allowed. `scripts/check-community.py` enforces it, together with the
size limits (500 KiB of text, 256 KiB a file, 512 files), the version parity, the 17 specialists in
both forms, the absence of commands, code fences, credentials and addresses outside a short list,
and that every file the text points to exists in the bundle.

## What is different from the full plugin

- Mixxed Feel is described in prose and its choices are made by reading the library inline. The
  seeded Python sampler and the contract validator exist only in the full plugin, so a page from
  the Community bundle cannot be reproduced from a seed. The bundle says so in its own text.
- Images the user provides are not embedded, because that needs a tool the bundle does not carry.
  The page marks where each image would go.
- Publishing goes through a Claude Artifact, ChatGPT Sites or the plain HTML file. The `dumps`
  publisher and the self-hosted route belong to the full plugin.

The full plugin does not change. Its files, its manifests and the release assets are the same.

## Compatibility

Install one of the two, not both. They ship the same skill name and the same agents, so both
together would show each of them twice. Moving from one to the other means removing the first.

The full plugin still installs from `grippado/dump-this` as `dump-this@dump-this` and
`dump-this@dumps`. Having the folder in the repository adds nothing to that install: Claude Code
reads `skills/` and `agents/` at the root, not the nested folder.

## Why a permanent folder

The directory remembers the repository and the plugin path of a submission, and neither can be
changed afterwards. The path is `community/dump-this`. It sits outside `skills/`, `agents/`,
`commands/` and `hooks/` on purpose, so no tool that scans those folders finds it. It does not
carry a `marketplace.json`, so it does not create a second marketplace.

## Before a submission

The bundle has to be on a tag. The submission form takes the repository, the branch or tag and the
plugin path; auto-publish stays off. The folder first ships in `v1.6.0`; `v1.5.1` and earlier do not contain it. The listing links in its
manifest first ship in `v1.6.1`, so a submission points at that tag or a later one. The release is a separate step with its own
approval, and nothing in this repository submits anything.
