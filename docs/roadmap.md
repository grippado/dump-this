# Roadmap (not available yet)

Everything on this page is planned work. None of it exists in v1.4.0, and none of it blocks that release. Each item ships separately, after the first release, as its own pull request with a changelog entry.

## What exists now

- The four-level style dial: classic, refined, bold and avant-garde.
- Style Pack v1: a JSON schema, one example pack (`field-notes`) and the validator `tools/validate-style-pack.py`.
- Recipes as Markdown files under `skills/dump-this/recipes/`.

## Image preservation (LAB-523)

### Goal

Keep the images from the source material when the page is generated, instead of dropping them.

### Scope

Port the work from the legacy `grippado/dumps` pull request #43 into this repository as a new pull request, with a changelog entry. The existing id LAB-523 is preserved. The legacy pull request stays untouched as a reference and is not merged.

### Acceptance criteria

- The pull request in this repository references LAB-523 in its title and in the changelog entry.
- A generated page keeps every image that was present in the source and records an alt text for each.
- The page stays self-contained and works offline, with no remote image fetch at view time.
- No credential, personal path or private image appears in the diff.
- The checks in the [`CONTRIBUTING.md`](../CONTRIBUTING.md) checklist pass.

### Status

Not started.

## Mixed Feel

### Goal

Let the user ask for a feeling instead of a style level, and let the agent turn it into a coherent design.

### Scope

- Input: desired feelings, the content type, an intensity and a choice between automatic and expressed selection.
- Reproducible randomization from a seed, so the same seed gives the same result.
- Variation across font pairings, color roles, composition, geometry, textures, effects and motion.
- Limits for contrast, keyboard use, a 360px viewport and reduced motion.
- An explicit style named by the user is always respected and never overridden.

### Acceptance criteria

- The same seed and the same input produce the same design choices.
- Every generated page keeps at least 4.5:1 contrast for normal text, works with a keyboard, has no horizontal scroll at 360px and disables motion under `prefers-reduced-motion`.
- A request that names a style or level produces that style, with no Mixed Feel variation applied on top.
- The chosen feelings, intensity and seed are stated in the page colophon.

### Status

Not started.

## Bring Your Own Style / DS

### Goal

Make Bring Your Own Style / DS the sixth style direction, so a team can apply its own design system without publishing it.

### Scope

- A versioned pack manifest: namespaced id, version, author, license, compatibility, tokens, feelings, rules and preview.
- Structural recipes made of parts that can be combined.
- A schema validator for the manifest, plus examples.
- A curated static OSS catalog, fed by pull request.
- A smoke test for install, pin and rollback.
- No remote or unknown scripts, and no exposure of a private design system.

### Acceptance criteria

- A manifest missing any required field fails validation with a clear message.
- Two packs with the same id in different namespaces can coexist.
- The smoke test installs a pack, pins its version, upgrades and rolls back, in a throwaway profile, and the pinned version is unchanged after a failed upgrade.
- Packs and recipes contain no executable code, and the validator rejects any remote script reference.
- A private pack is used from a local path and nothing in the flow uploads it or writes it to the catalog.
- The catalog index is static, built from files reviewed in pull requests.

### Status

Not started.
