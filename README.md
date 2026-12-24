# dump-this

A skill that turns a request, a file or the current conversation into one polished, self-contained
HTML page, made the way a specialist would make it. It picks the specialist the job needs (report,
story, slides, dashboard, doc, comparison, changelog, landing), sets how far to push the design from
your own words, and then asks where to publish.

It works in Claude Code, Codex, claude.ai and ChatGPT. It needs no server, no account beyond the
harness you already use, and no credentials. It has no analytics. The only thing it writes is HTML.

English | [Português](README.pt-BR.md)

## Install

**Claude Code**

```bash
claude plugin marketplace add grippado/dump-this
```

```bash
claude plugin install dump-this@dump-this
```

Invoke it as `/dump-this:dump-this a report of what changed in this PR`, or ask for the page in plain
words. Update with `claude plugin update dump-this@dump-this`.

**Codex**

```bash
codex plugin marketplace add grippado/dump-this
```

```bash
codex plugin add dump-this@dump-this
```

Update with `codex plugin marketplace upgrade dump-this` followed by `codex plugin add dump-this@dump-this`.

**claude.ai and ChatGPT.** Both take the same skill ZIP, `dump-this.zip`, from the release assets.
claude.ai: Settings, Capabilities, Skills. ChatGPT: Plugins, the Skills tab, Add, Upload from your computer.
Whether ChatGPT offers skill uploads depends on your plan and workspace, and OpenAI checks each upload
before making it available. Only if your ChatGPT has no skill upload, use the compact text in
[`chatgpt/instructions.md`](chatgpt/instructions.md) as the instructions of a custom GPT or Project.
Details and the difference from `dump-this-openai.zip` are in [`docs/agent.md`](docs/agent.md).

## Where the page goes

Before delivering, the skill asks where to publish and offers only what the current harness can do:
a Claude Artifact in Claude, ChatGPT Sites in ChatGPT or Codex, a server you registered, or the HTML
file alone. With no publisher at all it leaves `index.html` in your workspace and says it was not
published. Nothing is published before you answer, unless your request already names one allowed
destination.

Internal company material follows the enterprise rules in
[`skills/dump-this/recipes/enterprise.md`](skills/dump-this/recipes/enterprise.md): approved destinations
only, never a personal host as a fallback.

## Coming from `dump-this@dumps`

The skill used to live inside the `dumps` publisher repository. Existing installs of
`dump-this@dumps` keep working and update through that marketplace. New installs should use
`dump-this@dump-this` from this repository. Do not keep both enabled.

## Style packs

A Style Pack v1 adds reusable design tokens, voice and presentation rules. Validate one with:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

## Styles and recipes

The style dial has four levels today: classic, refined, bold and avant-garde. A sixth direction,
Bring Your Own Style / DS, is planned and is not available yet (see [the roadmap](docs/roadmap.md)).
Today a pack is a local JSON file validated by `tools/validate-style-pack.py`. A private design system
never needs to be published: keep the pack on your machine. Details are in
[`docs/styles-and-recipes.md`](docs/styles-and-recipes.md).

## Pages site

The landing page lives at https://grippado.github.io/dump-this/ (English) and
https://grippado.github.io/dump-this/pt-BR/ (Português), once GitHub Pages is enabled for this
repository.

## Contribute

Style packs and recipes are welcome through pull requests. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Privacy, terms and support

Privacy: [docs/privacy.md](docs/privacy.md). Terms: [docs/terms.md](docs/terms.md). Support: [docs/support.md](docs/support.md).

## License

MIT. See [LICENSE](LICENSE).
