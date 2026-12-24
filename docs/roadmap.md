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

## Mixxed Feel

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
- A request that names a style or level produces that style, with no Mixxed Feel variation applied on top.
- The chosen feelings, intensity and seed are stated in the page colophon.

### Status

In the skill on `main`, not released yet. `recipes/mixxed-feel.md` takes one or two feelings, the content type, an intensity and an automatic or expressed choice, and runs the seeded sampler beside the skill (`mixxed-feel/sample.py` with `mixxed-feel/library.json`). The same seed and inputs give the same choices. An explicit style is never varied unless the user asks for an overlay, and an overlay only varies texture, effects, motion and rhythm. It is not in the ChatGPT instructions text, which has no room under its 8,000 character limit. The Director, Composer and Critic agents, the 8 recipe and 6 style specialists and the comparison gallery are still prototypes outside the skill (`prototypes/mixxed-feel`). The ArtDirection v1 contract (`spec/art-direction/v1`) and the sampler are covered by tests. Bring Your Own Style / DS is not started.

## Creative direction specialists

### Goal

Turn the eight existing recipe personas into distributed specialists and add six visual specialists: Classic, Refined, Bold, Avant-garde, Mixxed Feel and Bring Your Own Style / DS (built on Style Pack v1, keeping its schema and URLs). There are two axes, not 48 agents: one recipe specialist plus one visual specialist per page, with a Director, Composer and Critic only when needed. Mixxed Feel works as a direct pick and as an overlay on any recipe and style, so 8 recipes by 6 visual specialists give 48 combinations, each with several coherent interpretations.

The approved landing anchor for this work, shown only as roadmap: "Remix the feel. Bring your own creative direction to every dump." (pt-BR, not a literal translation: "O estilo é só o começo. Dê sua cara a cada dump.")

### Scope

- An optional headless creative director, as a native subagent or subcommand in Codex and Claude Code, with an inline fallback in any harness.
- The director receives a prose prompt with the intent, audience, primary and secondary emotion, intensity, recipe plus style, and the tokens or design system the user authorized.
- It returns a versioned `ArtDirection` contract: invariants (content, brand, legibility, accessibility), degrees of freedom, a concept and signature element derived from the content itself, a concrete direction per section, roles for color, type, rhythm, grid, interaction and motion, constraints and a seed.
- The Composer applies the contract. The Critic checks coherence, originality and accessibility and iterates within a budget.
- The seed reproduces the contract's degrees of freedom. It does not promise a deterministic model.
- Limits: no recursive agents, no executing code from a pack, no publishing by a specialist, and no leaking of a private brief.

### Acceptance criteria

- The `ArtDirection` v1 schema has a validator and three valid examples.
- A demo uses the same content with three interpretations and shows the prompt behind each.
- A test shows the inline fallback produces a valid contract when no subagent exists.
- A test shows the Critic loop stops at its budget.
- Guardrail tests show no network call, no publish call and no private brief in the output.
- Style Pack v1 files and their URLs keep validating unchanged.

### Status

In the skill on `main`, not released yet. Seventeen specialists (8 recipe, 6 style, and the Director, Composer and Critic) come from one source, `tools/specialists.json`, in two formats: `skills/dump-this/specialists/` inside the skill, so both ZIPs carry them, and `agents/` as read-only Claude Code subagents named `dump-this:<id>`. `recipes/specialists.md` sets three routes: by default the skill reads the recipe and style guides inline with no subagent; the specialists route runs them as subagents when the user asks for specialists by name; the creative route (Mixxed Feel, overlay, named feelings, creative direction) adds the sampler, Director, Composer and Critic, with an inline fallback where the harness has no subagents. The ArtDirection v1 validator and schema ship in the skill. A static demo with the same fictional content in three interpretations (Classic and two Mixxed Feel directions, with their prompts) is in `prototypes/mixxed-feel/demo/`. Not done: native Codex custom agents (Codex gets the portable files and starts a subagent from them), a Critic loop test against a real client.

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
