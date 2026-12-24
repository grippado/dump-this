# dump-this: a dump made by a specialist, in your favorite harness

`dump-this` is a skill that turns a request, a file or the current conversation into one polished,
self-contained HTML page. Before writing, it picks the specialist the job needs and follows that
specialist's recipe:

| Type | Specialist | What you get |
|---|---|---|
| report | senior analyst | TL;DR first, findings with evidence and confidence, recommendations |
| story | magazine editor | hero with key numbers, cast, real timeline, turning points |
| slides | presentation coach | one idea per slide, keyboard and swipe, notes, prints to PDF |
| dashboard | data visualization specialist | KPI tiles, the right chart per question in inline SVG, raw data |
| doc | technical writer | table of contents, steps with copy buttons, reference tables |
| comparison | decision advisor | verdict first, weighted criteria, option cards |
| changelog | release manager | grouped changes, breaking changes with migration |
| landing | product marketer | benefit headline, proof, features, call to action |

Every page also follows a shared base: light and dark themes, readable on a phone, accessible, answer
first, and real data only (it never invents numbers, dates or quotes).

The skill needs no server, no account beyond your harness and no credentials. It has no analytics and
makes no network request of its own.

## Install

### Claude Code

```bash
claude plugin marketplace add grippado/dump-this
```

```bash
claude plugin install dump-this@dump-this
```

In a new session, invoke `/dump-this:dump-this a report of what changed in this PR` or ask for the
page in plain words. Update with `claude plugin update dump-this@dump-this`. Claude Code tracks the Git
source and identifies a version by its commit.

### Codex

```bash
codex plugin marketplace add grippado/dump-this
```

```bash
codex plugin add dump-this@dump-this
```

Codex keys its cache by the plugin version. To update, run `codex plugin marketplace upgrade dump-this`
and then `codex plugin add dump-this@dump-this` again.

### claude.ai (Skills)

Download the `dump-this.zip` attached to the release you want, open Settings, Capabilities, Skills in
claude.ai and upload it. claude.ai does not refresh it by itself: upload the new ZIP to update.

### ChatGPT (custom GPT or Project)

ChatGPT does not load skill folders. Paste [`chatgpt/instructions.md`](../chatgpt/instructions.md) as
the instructions of a custom GPT or of a Project, so every chat in it uses them.

### Coming from `dump-this@dumps`

The skill used to live in the `dumps` publisher repository, and `dump-this@dumps` keeps installing and
updating from this repository. New installs should use `dump-this@dump-this`. Do not enable both.

## Where the page goes

**The skill asks where to publish.** Before delivering, it offers only what your harness can really
do: a Claude Artifact when running in Claude, ChatGPT Sites when running in ChatGPT or Codex, a
self-hosted publisher you installed (for example the [dumps](https://github.com/grippado/dumps)
server), and the HTML file alone. It does not ask when your request already names one allowed
destination, when you already chose one for the same page, when the profile is `file` or when the run
is not interactive.

Set `DUMP_THIS_PUBLISHER` in the profile to steer the recommendation and non-interactive runs:

| Value | Delivery |
|---|---|
| `native` | The publisher exposed by the signed-in harness. Never a self-hosted publisher. |
| `file` | Keep the HTML in the approved local workspace. |
| `auto` or unset | A native publisher, then a verified self-hosted one, then the HTML file. |
| an adapter name (for example `dumps`) | That self-hosted publisher, after verifying its destination. |

The skill never changes accounts, never asks for credentials in chat and never silently moves from a
native route to a personal host. If the active harness cannot publish, it leaves the HTML ready and
says it was not published. Each publisher is a small adapter under
[`skills/dump-this/publishers/`](../skills/dump-this/publishers/); the routing rules are in
[`recipes/publishing.md`](../skills/dump-this/recipes/publishing.md).

## The style dial: from conservative to master innovation

| Level | Say it like | What changes |
|---|---|---|
| 1 classic | "conservative", "for the board" | strict grid, near-black on white, one restrained accent, no motion |
| 2 refined | "clean", "minimal" | modern grotesk, hairlines instead of shadows, one perfect detail |
| 3 bold (default) | nothing, or "bold" | display type, oversized headlines, asymmetric editorial layout, a signature element made from the content |
| 4 avant-garde | "go wild", "experimental" | a strong concept first (newspaper front page, instrument panel, Swiss poster), generative SVG from the data |

You can also name an art direction in prose ("like a Swiss poster", "terminal aesthetic"). Content and
accessibility never move with the dial. Every page ends with a one-line colophon naming the level and
the concept.

## Style packs

A Style Pack v1 adds reusable design tokens, voice and presentation rules to the built-in dial. See the
[pack format and validator](style-packs.md).

## Enterprise and internal publishing

For company material, see [enterprise.md](enterprise.md).

## Tips for better dumps

- Name the type when you know it: "dump this as a comparison".
- Give it the data: attach the CSV, paste the notes, point to the file.
- Iterate: "make the KPI row compare with last month" and publish again.
