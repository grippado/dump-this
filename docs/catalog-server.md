# Catalog server

[Português](pt-BR/catalog-server.md)

A read-only [MCP](https://modelcontextprotocol.io) server for the [catalog](marketplace.md), in `mcp/`. It is
source code with tests. It is not deployed, and no public address exists yet.

## Tools

| Tool | Input | Output |
|---|---|---|
| `list_catalog` | kind, cursor, limit up to 20 | latest version of each item, without file text |
| `search_catalog` | up to 5 keywords and 5 tags, kind, cursor, limit | the same shape, filtered |
| `get_catalog_item` | id, version, skill version | files with SHA-256, author, license, compatibility, provenance |
| `recommend_combinations` | recipe or goals, up to 2 feelings, style, skill version | recipe, style and pack references with reasons |

Catalog items are served exactly as stored in the snapshot. When `SOURCE_COMMIT` is a full lowercase commit SHA,
every successful answer also carries `deployment.commit` beside `snapshotId`. It says which source was deployed,
it is not part of any item and no checksum covers it.

To check an item, take `item` from `get_catalog_item`, remove `itemSha256`, serialize the rest as JSON with sorted
keys, no spaces and non-ASCII characters left as they are, and take the SHA-256 of the UTF-8 bytes. `list_catalog`
and `search_catalog` leave `files` out, so their entries cannot be checked alone.

All four declare `readOnlyHint: true`, `destructiveHint: false` and `openWorldHint: false`. Inputs are closed:
ids, fixed tags and short lowercase keywords. There is no free text, URL or file field. An explicit style is
never replaced by a recommendation.

## Protocol and limits

Streamable HTTP on `POST /mcp`, built with the official TypeScript SDK. It serves the 2026-07-28 revision and
the older `initialize` handshake, without sessions. A request body is limited to 16 KiB, a batch of messages is
refused and no subscription stream is opened, so one request is one call. Without the rate limit binding the
Worker answers 503, and the unnamed environment has another Worker name. A request with an
`Origin` header that is not listed gets 403. Outside `/mcp` there is only the OpenAI domain challenge path,
which answers 404 until a token is configured.

The rate limit uses the Cloudflare rate limiting binding keyed by client address (the /64 prefix for IPv6): 120 requests a minute in
debug and 600 in production. It is approximate and counted per Cloudflare location. Many users of one AI
service can share an address, so the production value needs to be watched.

## What is recorded

The server code writes no request log, keeps no database, sets no cookie and calls no other service. Workers
observability is turned off in `mcp/wrangler.jsonc`. Cloudflare, which would host it, still processes network
metadata such as the client address, keeps its own security and aggregate usage records under its own terms,
and the rate limit counts requests by address for one minute. This is not a promise of no logs.

## Run it locally

```bash
cd mcp
```

```bash
pnpm install --frozen-lockfile
```

```bash
pnpm test
```

```bash
pnpm dev
```

The last command serves `http://127.0.0.1:8787/mcp`. No Cloudflare account or login is needed.

## Environments and cost

| Environment | Worker | Proposed hostname |
|---|---|---|
| debug | `dump-this-mcp-debug` | `dump-this-mcp-debug.gripp.link` |
| production | `dump-this-mcp` | `dump-this-mcp.gripp.link` |

Neither hostname exists. Both environments have `workers_dev` off and no route, so an accidental deploy has
no public address. The catalog is bundled in the Worker: a deploy replaces it atomically and a rollback is a
redeploy. The Workers free plan allows 100,000 requests a day and 10 ms of CPU per request; the paid plan
starts at 5 US dollars a month. CPU time on Cloudflare has not been measured.
