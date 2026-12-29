# dump-this

**Pages that look made, not generated.** A skill that turns a request, a file or the whole
conversation into one self-contained HTML page, built the way a specialist would build it.

[![Anthropic skill listed](site/assets/anthropic-listed.svg)](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory)
[![ChatGPT and Codex, standalone via GitHub](site/assets/openai-standalone.svg)](https://github.com/grippado/dump-this/releases/tag/v1.6.1)
[![Release v1.6.1](https://img.shields.io/badge/release-v1.6.1-15120f)](https://github.com/grippado/dump-this/releases/tag/v1.6.1)
[![MIT](https://img.shields.io/badge/license-MIT-15120f)](LICENSE)

[Website](https://grippado.github.io/dump-this/) · [Gallery](https://grippado.github.io/dump-this/#gallery) · [Marketplace](https://grippado.github.io/dump-this/marketplace/) · [Contribute](CONTRIBUTING.md) · English | [Português](README.pt-BR.md)

The listing link opens the plugin in the Anthropic plugin directory (Community). A listing is not a
review seal or an endorsement by Anthropic.

The ChatGPT and Codex badge is ours, not OpenAI's: dump-this is not in the OpenAI directory, and you install it
from the GitHub release. [Why it is not published yet](https://grippado.github.io/dump-this/openai/).

## Against the default look

Ask a model for a page and you tend to get the same page: a centred gradient hero, three identical
cards, the same voice. dump-this picks the specialist the job needs (report, story, slides, dashboard,
doc, comparison, changelog or landing), reads how far to push the design from your own words, and follows
written rules: real data only, no invented numbers or quotes, readable contrast, keyboard use and a 360px
screen.

Same fictional changelog, asked three ways: classic, Mixxed Feel calm and trust, Mixxed Feel drama and
urgency. These are saved outputs of the skill; [how they were made](https://grippado.github.io/dump-this/examples/interpretations/).

![Three interpretations of one fictional changelog: a plain printed record, a teal timeline and a stage-lit release](docs/assets/interpretations.jpg)

<table>
<tr><td width="50%"><a href="site/examples/changelog/index.html"><img src="site/examples/thumbs/changelog.jpg" alt="Changelog page example"></a></td><td width="50%"><a href="site/examples/comparison/index.html"><img src="site/examples/thumbs/comparison.jpg" alt="Comparison page example"></a></td></tr>
<tr><td width="50%"><a href="site/examples/doc/index.html"><img src="site/examples/thumbs/doc.jpg" alt="Doc page example"></a></td><td width="50%"><a href="site/examples/landing/index.html"><img src="site/examples/thumbs/landing.jpg" alt="Landing page example"></a></td></tr>
</table>

## Quickstart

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

**claude.ai.** Install it from the [Anthropic plugin directory](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory): open the listing and select Add.
That is the [Community build](#anthropic-community-listing), and Anthropic says skills need code execution turned on.
Manual alternative, with the full skill: upload
[`dump-this.zip`](https://github.com/grippado/dump-this/releases/download/v1.6.1/dump-this.zip), following
[Anthropic's help on skills](https://support.claude.com/en/articles/12512180-use-skills-in-claude).

**ChatGPT.** dump-this is not in the OpenAI directory. Upload
[`dump-this.zip`](https://github.com/grippado/dump-this/releases/download/v1.6.1/dump-this.zip): Plugins, the Skills tab, Add, Upload from your computer. Whether
ChatGPT offers skill uploads depends on your plan and workspace, and OpenAI checks each upload before
making it available. Only if yours has no skill upload, use
[`chatgpt/instructions.md`](chatgpt/instructions.md) as the instructions of a custom GPT or Project.

Every release ships [`SHA256SUMS`](https://github.com/grippado/dump-this/releases/download/v1.6.1/SHA256SUMS). See the [v1.6.1 notes](https://github.com/grippado/dump-this/releases/tag/v1.6.1) and
[`docs/agent.md`](docs/agent.md).

### Anthropic Community listing

The [listed plugin](https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory) is the Community build: 1 skill and 17 agents, only Markdown, JSON and PNG.
It differs from the full plugin above: no seeded Mixxed Feel sampler or contract validator, images you
provide are not embedded, and publishing goes only to a Claude Artifact, ChatGPT Sites or the HTML file.
Install one of the two, not both. Details in [`docs/community.md`](docs/community.md).

## Specialists and Mixxed Feel

The 17 specialists are 8 for page types, 6 for visual directions (classic, refined, bold, avant-garde,
Mixxed Feel and byos) and a Director, a Composer and a Critic. A normal request uses two short guides
with no subagent. The specialist and creative routes run when you ask for them.

**Mixxed Feel** takes one or two feelings (calm, joy, urgency, trust, curiosity, drama) and an intensity
from 1 to 5, or infers them and tells you. In the full plugin a seeded sampler makes the same seed and
inputs give the same choices; the text of the page still varies between runs.

## Recipes, styles and bring your own

The dial has four levels: classic, refined, bold and avant-garde. A local Style Pack v1 adds your tokens,
voice and presentation rules, and the byos specialist applies it. A private design system never needs to
be published. A first-class Bring Your Own Style / DS direction, with import and a catalog, is
[roadmap](docs/roadmap.md), not available. Details in
[`docs/styles-and-recipes.md`](docs/styles-and-recipes.md). Validate a pack with:

```bash
python3 -I tools/validate-style-pack.py skills/dump-this/style-packs
```

## HTML first, publishing optional

The result is an `index.html` you own. Before delivering, the skill asks where to publish and offers only
what the harness can do: a Claude Artifact, ChatGPT Sites, a server you registered, or the file alone.
Nothing is published before you answer, unless your request already names one allowed destination. It
needs no server, no credentials and no account beyond your harness, and has no analytics. See
[privacy](docs/privacy.md). Internal company material follows
[the enterprise rules](skills/dump-this/recipes/enterprise.md).

## Coming from `dump-this@dumps`

The skill used to live inside the `dumps` publisher repository. Existing installs of
`dump-this@dumps` keep working and update through that marketplace. New installs should use
`dump-this@dump-this` from this repository. Do not keep both enabled.

## Contribute

Recipes, style packs and fixes are welcome by pull request. Start with [CONTRIBUTING.md](CONTRIBUTING.md)
and browse what exists in the [marketplace](https://grippado.github.io/dump-this/marketplace/).

## Support, terms and license

[Support](docs/support.md) · [Terms](docs/terms.md) · [Privacy](docs/privacy.md) · MIT, see [LICENSE](LICENSE).

## Credits

Built with [flux](https://grippado.github.io/flux/), followed in [Violeet](https://grippado.github.io/violeet/)
and published, when you choose it, with [Dumps](https://grippado.github.io/dumps/). None of them is
required to use dump-this.
