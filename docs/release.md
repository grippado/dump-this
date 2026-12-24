# Release

A release is manual on purpose. No workflow in this repository tags, publishes a release, a package
or a marketplace entry; `scripts/release-check.sh` fails if one ever does. The person who owns the
repository runs each step below.

## Before the tag

1. Start from a clean checkout of `main`.
2. Run `scripts/release-check.sh`. It checks the version everywhere, the guardrails, the docs
   parity, the generated site, the sample page and the site at 360px, that the dist build is
   reproducible, and a clean install plus an upgrade and rollback from `v1.3.0` and from `v1.4.0` for Claude Code
   and Codex, under both `dump-this@dump-this` and `dump-this@dumps`, in throwaway profiles.
3. Rename `[Unreleased]` in `CHANGELOG.md` to the version and date, in its own commit.

## Tag and release

1. Create an annotated tag `vX.Y.Z` on that commit and push it.
2. Run `scripts/build-dist.sh` and create the GitHub release with `dump-this.zip`,
   `dump-this-openai.zip`, `dump-this-chatgpt.txt` and `SHA256SUMS`.
3. Check that the checksums of the uploaded files match `SHA256SUMS`.

## After the release

- Run the real smoke from the published tags: `tests/remote-smoke.sh vPREVIOUS vNEW`. It stops before any install
  if a tag is missing on the remote, then installs from GitHub in throwaway profiles for Claude Code and
  Codex, under `dump-this@dump-this` and `dump-this@dumps` (a local marketplace named `dumps` pointing at the
  remote tag, so nothing in the `dumps` repository is touched), upgrades to the new tag and rolls back. It also
  checks that the real profiles are unchanged.

- In the `dumps` repository, a separate pull request moves the `dump-this@dumps` pin from `v1.3.0`
  to the new tag. Until then that marketplace keeps serving the old, identical tree.
- Catalog submissions (Claude directory, OpenAI plugins) are separate steps, each approved on its own.
- Compatibility with `dump-this@dumps` and the legacy URLs lasts at least 2 releases and 60 days,
  whichever is longer.

## Rollback

- Before the tag: nothing is public, drop the branch.
- After the tag: mark the GitHub release as a pre-release or delete it, and publish a fixed patch
  version. Do not move or reuse a tag that anyone may have pinned.
- `dumps` pin: revert the pin pull request. Pinned clients keep the previous tree.
