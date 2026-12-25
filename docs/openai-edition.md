# OpenAI edition

[Português](pt-BR/openai-edition.md)

A separate build of the plugin: the same skill plus an optional connection to the [catalog server](catalog-server.md).
The plain ZIPs, the Claude plugin and the Community build do not change. Nothing is submitted and there is no
production server.

## What the edition adds

- `mcp.json` with one Streamable HTTP server and no authentication.
- `skills/dump-this/recipes/catalog.md`, and one short section in `SKILL.md` that points to it.
- Review test cases and release notes in `plugin.json`, from `openai/review.json`.

## Build

For local testing, against `pnpm dev` in `mcp/`:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url http://127.0.0.1:8787/mcp --local
```

```bash
bash tests/openai-edition-gate.sh
```

For submission, only after the production server exists and the demo is recorded. `DEMO_URL` is a placeholder:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url https://dump-this-mcp.gripp.link/mcp --demo-url DEMO_URL --submission
```

The result is `dist-openai/dump-this-openai-catalog.zip`. `--submission` accepts only the production server and refuses a placeholder demo address.

## Checked locally

With Codex CLI and a local server, using a throwaway project and ignoring the user configuration:

| Case | Result |
|---|---|
| edition installed as a plugin in an empty Codex home | the four tools are listed by the app server |
| the other positive cases and two negative cases | listed, searched, recommended and fetched as expected; no tool for the general question or the write request |
| page from named feelings | called `recommend_combinations` with the style `mixxed-feel`, then `get_catalog_item` for the recipe and the style, with no pack; the colophon names ids, versions, author, license and snapshot |
| remote address given as a style source | called no catalog tool and asked for the file or a catalog id |
| page, server not running | said the live catalog was not available, used the bundled files, wrote that in the colophon and named no catalog id |
| browsing, server not running | said so, offered the bundled styles and made no page |

The review cases ran with the skill copied into a project and the server configured by hand.

Not checked: ChatGPT, a remote server, the OpenAI portal, and a model session with the installed plugin.

## Gates, in order

Each needs an explicit approval.

1. Review and merge the catalog, then the server, then this edition.
2. Deploy the [temporary debug address](catalog-server.md#temporary-debug-address); the custom domain creates its DNS record and certificate.
3. Test from ChatGPT and Codex against the debug server and record the demo.
4. Add the production route, deploy `dump-this-mcp.gripp.link` with `SOURCE_COMMIT` set to the deployed commit
   and merge the update of the privacy, security and server pages, which today say there is no production deployment.
5. Verify the publisher and the domain in the portal. The domain token goes in the `OPENAI_CHALLENGE_TOKEN` variable.
6. Bump the version, release and build with `--submission`, which needs the production address and the demo link.
7. Install that exact package and confirm the four tools are listed. If they are not, stop and do not submit.
8. Submit.

## Open risk in the portal

The portal message seen by the maintainer is "We are not accepting more skills-only submissions at this time",
although the public documentation still describes that flow. OpenAI's documentation also says that adding an MCP server
to an existing skills-only plugin is not supported. Before gate 5, check whether the account already has a
skills-only draft with this name. If it does, the MCP version may need a new plugin entry.

The submission guide puts `auth` inside each server entry under `extensions["com.openai"]`. The public schema of
`mcp.json` does not allow that key, and Codex CLI 0.180.0 ignored the whole server when the installed plugin had
it. So the block is written only with `--submission`, and as built that package does not give Codex the server.
This blocks the submission, not the debug tests.

In a local test with `codex mcp list`, a package in the Codex format (`.codex-plugin/plugin.json` with
`mcpServers` pointing to `.mcp.json`, and no root `plugin.json`) kept the server with the same `auth` block. That
only shows the configuration is read; whether the portal accepts that format with the review data is not known.
Decide the format before gate 6, and gate 7 confirms it.

## Test against the debug address

Two separate tracks. Record for each case: the tool chosen, its arguments, the result, `snapshotId`,
`deployment.commit`, and that no argument carries conversation text. The cases are in `openai/review.json`.

**ChatGPT, server only.** At `https://chatgpt.com/plugins`, choose the plus button, **Add custom MCP server**,
enter `https://dump-this-mcp-debug.gripp.link/mcp` with no authentication, accept the risk warning and create it
as a plugin. Confirm four tools. This tests the server without the skill: run positive cases 1 to 4 and the three
negative cases. Positive case 5 needs the skill. The expected behaviour in that file assumes the skill, so here
the test is only the tool choice: the right tool in cases 1 to 4 and no call in the negative ones. Custom servers depend on the account and workspace policy.

**Codex, installed edition.** Build against the debug server, without `--local` or `--submission`:

```bash
python3 -I scripts/build-openai-edition.py --mcp-url https://dump-this-mcp-debug.gripp.link/mcp
```

Unzip the result into `plugins/dump-this/` of an empty folder and add `.agents/plugins/marketplace.json` there:

```json
{"name": "local-debug", "plugins": [{"name": "dump-this", "source": {"source": "local", "path": "./plugins/dump-this"},
  "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"}, "category": "Productivity"}]}
```

From that folder, in an empty Codex home so your own setup is not touched. Sign in there, and note that skills
kept elsewhere in your home folder are still visible:

```bash
export CODEX_HOME="$(mktemp -d)"
```

```bash
codex login
```

```bash
codex plugin marketplace add "$PWD"
```

```bash
codex plugin add dump-this@local-debug
```

```bash
codex mcp list
```

Run the five positive and three negative cases, then one page request after expiry or removal to see the
fallback notice. Undo with:

```bash
codex plugin remove dump-this@local-debug
```

```bash
codex plugin marketplace remove local-debug
```

The Codex track passes when the eight cases behave as written and the fallback names no catalog id. Then run
`codex logout` and close that terminal.

## Demo script

1. Show the plugin installed and the connection listed with four tools.
2. Run the first positive case: list the style packs. No page is created.
3. Run the recommendation case and read the reasons.
4. Run the page case and show the colophon with ids, versions and license.
5. Run the second negative case and show that the remote address is not followed.
6. Turn the server off, ask for a page again and show the fallback notice.

## Review checklist

- [ ] Server answers over HTTPS with a valid certificate on the production hostname.
- [ ] `tools/list` shows four tools, each with `readOnlyHint`, `destructiveHint` false and `openWorldHint` false.
- [ ] Five positive and three negative cases pass in ChatGPT and Codex.
- [ ] The package built with `--submission`, installed, lists the four tools.
- [ ] Demo recording is reachable by a reviewer without an account of ours.
- [ ] Privacy, terms and support links open and match what the server does.
- [ ] Listing text claims no community, numbers or popularity that do not exist.
- [ ] Domain challenge returns the token as plain text.
- [ ] Dashboard attestations and country targeting reviewed by the publisher.
