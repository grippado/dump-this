# Catalog server

[Português](pt-BR/catalog-server.md)

A read-only [MCP](https://modelcontextprotocol.io) server for the [catalog](marketplace.md), in `mcp/`. It is source code with tests, deployed to [production](#production-on-workers-paid-deployed-2026-12-26) on 2026-12-26.
No published release of dump-this points to it yet.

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
Worker answers 503, as it does on `/mcp` in production without a full source commit. The unnamed environment has
another Worker name. A request with an
`Origin` header that is not listed gets 403. Outside `/mcp` there is only the OpenAI domain challenge path,
which answers 404 until a token is configured.

The rate limit uses the Cloudflare rate limiting binding keyed by client address (the /64 prefix for IPv6): 120 requests a minute in
debug and 600 in production. It is approximate and counted per Cloudflare location. Many users of one AI
service can share an address, so the production value needs to be watched.

The binding lets short bursts through: in the debug pilot 160 requests in 3 seconds all passed. So the Worker also
refuses more than 100 requests in 10 seconds from one address, counted in the memory of each isolate, with 429 and
`retry-after: 10`. This is best effort and not a global cap, and a refused request still counts as a Worker request.
On Cloudflare, on 2026-12-26, neither a burst of 115 requests nor 700 requests in about 50 seconds from one address
got a 429, so **neither limit is a guaranteed ceiling** for cost or abuse. For a strict global limit Cloudflare points to
[Durable Objects](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/); that is an option, not
implemented. A shared address such as the one of an AI service can hit the burst guard in a short peak while
far from the limit per minute.

## Before production

These are the Free plan thresholds. Production runs on Workers Paid, [below](#production-on-workers-paid-deployed-2026-12-26). On the
Free plan, stop the rollout and decide again if any of these happens during the first production window:

| Signal | Stop when |
|---|---|
| CPU exceeded, error 1102 | any |
| Invocation that failed | any |
| CPU time P99 | above 10 ms |
| Daily requests of the account | above 50,000, half of the free plan |
| Daily request limit, error 1027 | any |
| 429 seen by users of an AI service | any confirmed report |

The pilot saw no 1102 in 563 requests, a P99 of 8.7 ms and a P999 of 25.5 ms, many of those requests being cheap
refusals. A later reading of the same Worker, 938 requests in one day, showed a P99 of 14.6 ms, above the threshold. Neither
reading shows behaviour under load. The free plan limit of 100,000 requests a day is shared by the
whole account. A zone rate limiting rule on the free plan counts by path and address for 10 seconds and cannot
match a hostname, so a rule for `/mcp` would also affect any other service on that path in the zone; none is
proposed.

## What is recorded

The server code writes no request log, keeps no database, sets no cookie and calls no other service. Workers
observability is turned off in every Wrangler file. Cloudflare, which hosts any deployment, still processes network
metadata such as the client address, keeps its own security and aggregate usage records under its own terms,
the rate limit counts requests by address for one minute, and each isolate counts requests by address in 10 second windows. The address can stay in that memory until other
addresses push it out or the isolate ends, at most 1,000 addresses. The maintainer can read Cloudflare's totals and sampled
request data for the hostname and, while testing, stream live requests with `wrangler tail`, which shows headers,
including the client address, and location data. [Privacy](privacy.md#optional-catalog-server-openai-edition) has the retention that was verified. This is
not a promise of no logs.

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

| Environment | Worker | Hostname |
|---|---|---|
| local, `env.debug` | `dump-this-mcp-local` | none |
| temporary debug, `wrangler.debug.jsonc` | `dump-this-mcp-debug` | `dump-this-mcp-debug.gripp.link` |
| production, `wrangler.production.paid.jsonc` (Free file: `wrangler.production.jsonc`) | `dump-this-mcp` | `dump-this-mcp.gripp.link` |

The production address was deployed on 2026-12-26. `mcp/wrangler.jsonc` has no route and `workers_dev` off, so an
accidental deploy from that file has no public address. The catalog is bundled in the
Worker: a deploy replaces it atomically and a rollback is a redeploy. The Workers free plan allows 100,000
requests a day and 10 ms of CPU per request; the paid plan starts at 5 US dollars a month. CPU figures from
Cloudflare come from the debug pilot, above, and from the first production day, below.

## Temporary debug address

**Removed on 2026-12-25.** The steps below are kept to repeat a pilot.

`mcp/wrangler.debug.jsonc` routes the custom domain `dump-this-mcp-debug.gripp.link`, for testing with ChatGPT
and Codex. Merging and CI deploy nothing. A deploy
is a manual step after approval, from a clean checkout of a commit that is on `main`. This prints what would be
deployed, without logging in:

```bash
bash scripts/deploy-mcp-debug.sh --dry-run
```

The deploy itself needs a Wrangler login and an explicit confirmation:

```bash
CONFIRM_DEBUG_DEPLOY=dump-this-mcp-debug.gripp.link bash scripts/deploy-mcp-debug.sh --days 7
```

**Expiry.** The script sets `EXPIRES_AT`, 7 days ahead by default and 14 at most, and `SOURCE_COMMIT`. After
that instant the Worker answers 410 on every path. It also answers 410 if deployed from this file without a
valid date. Expiry stops the content, but the Worker stays attached and requests still count against the
account, so remove it when the tests end.

**Load.** 120 requests a minute per address and Cloudflare location (approximate), 16 KiB per request, no
batches, no streams and pages of at most 20 items. There is no total cap of its own: on the free plan the
daily request limit is shared by the Workers of the account that run code, and going past it produces errors.

**CPU.** In Node on a developer machine a call takes about 1 ms once warm and the first one in a new process takes
tens of milliseconds. The pilot numbers on Cloudflare are above. If Cloudflare reports exceeded CPU (error 1102),
stop testing.

**Rate limit binding.** The pilot deploy accepted it on the free plan. If a deploy ever refuses it, stop: do not
publish without it.

**Privacy.** Workers observability and Logpush are off and the code logs nothing. Cloudflare still processes
network metadata, and the hostname stays in public certificate transparency logs even after removal.

**Check after a deploy.** A 404 on `/` alone proves nothing. Expect the body `not found`, four tools, and a
call that returns the `deployment.commit` of the deployed commit:

```bash
curl -s https://dump-this-mcp-debug.gripp.link/
```

```bash
npx @modelcontextprotocol/inspector@2.20.0 --cli https://dump-this-mcp-debug.gripp.link/mcp --transport http --method tools/list
```

```bash
npx @modelcontextprotocol/inspector@2.20.0 --cli https://dump-this-mcp-debug.gripp.link/mcp --transport http --method tools/call --tool-name list_catalog
```

**Remove it.** From `mcp/`:

```bash
pnpm exec wrangler delete --config wrangler.debug.jsonc
```

Then confirm in the Cloudflare dashboard that the Worker, its custom domain and the DNS record for that exact
name are gone, and delete the certificate for the name under SSL/TLS, Edge Certificates, which is not removed
automatically. `wrangler rollback` only works from the second deploy on.

## Production address

`mcp/wrangler.production.jsonc` prepares the Worker `dump-this-mcp` on the custom domain
`dump-this-mcp.gripp.link`. It was deployed on 2026-12-26 with the Paid file of the section below. Merging or CI deploys nothing.
**On this account the commands of this section take `--plan paid`**, both for the deploy script and for the watch. The address has no expiry,
no listed origin (a request with an `Origin` header gets 403), a limit of 600 requests a minute per address and the
burst guard above. It has to stay public without authentication, so Access, WAF or bot rules must not cover it.

**Deploy.** Manual, after approval, from a clean checkout of a commit on `main` whose CI passed. The dry run needs
no login and no network:

```bash
bash scripts/deploy-mcp-production.sh --dry-run
```

```bash
CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp.gripp.link bash scripts/deploy-mcp-production.sh
```

The script refuses CI, a changed tree, a commit that is not on `origin/main` and a run without a terminal: without
one, Wrangler replaces an existing domain or DNS record without asking. It also turns off Wrangler's CI detection
and clears `CLOUDFLARE_ENV`, which would otherwise answer prompts alone or upload another Worker name to this
address.

Right before Wrangler it runs `scripts/mcp-production-preflight.py`, which only reads and needs
`CLOUDFLARE_API_TOKEN` (which also needs billing read access) and `CLOUDFLARE_ACCOUNT_ID`, the same ones Wrangler uses. It goes on only if the Worker,
the custom domain and the DNS record are all unused, or all already bound to each other. A mixed state, a route
covering the name, another account, a list it cannot read in full or an API error stop the deploy. It cannot close
the gap between its reading and the upload. The script also drops every other `CLOUDFLARE_*`, `WRANGLER_*`
and `CF_*` variable and refuses a `.env` file in `mcp/`, so Wrangler cannot be pointed elsewhere.

Wrangler uploads the Worker before it attaches the domain. If the second step fails on a first deploy, or you answer
`n`, a Worker without a domain stays and the next run is refused: check it in the dashboard, delete it and start
again. **If Wrangler asks to replace anything, type `n`: its default is yes, so Enter replaces.** A commit behind
`origin/main` needs `--rollback`. A deploy of the file without the script serves 503 on `/mcp`; that guard only
checks that a commit was given, not where the code came from. Only the two production files declare the name `dump-this-mcp`,
but a `--name` flag on any Wrangler command would override the file, so do not use it.

**Check**, from a checkout of the deployed commit. The last option sends 115 requests, 20 at a time, and expects 429, which would block your address for a while. In
production none came:

```bash
python3 -I scripts/mcp-verify.py https://dump-this-mcp.gripp.link/mcp --commit "$(git rev-parse HEAD)" --burst
```

It checks the root, the four tools, an unlisted `Origin`, the listed items, every item of the snapshot with its
SHA-256, the deployed commit, three refused calls, the search for `announce` and the burst guard.

**First 24 hours.** Only the maintainer's tests are meant to use the address: it is not listed in any directory or packaged in any release. That is not a technical restriction, and the name appears in public certificate transparency logs.
Right after the check with `--burst`, read the Cloudflare aggregates once from the deploy time:

```bash
python3 -I scripts/mcp-production-watch.py --since 2030-01-01T00:00:00Z
```

Exit 4 can happen on this first reading if the burst got 429 answers, about as many as the check printed, and exit 3 is possible, above all when the rows are sampled. Exit 3 is never a pass: read once more if the data is late, and if it
is still 3, do not move to the next gate and take it to the maintainer. A stop still counts. For the readings after 1, 6 and 24 hours, run the check again without `--burst` before each one, so the window has
real calls, and set `--since` to just after the burst. If the aggregates have not arrived yet, read again a few
minutes later. Read the aggregates on any report too.

The watch needs `CLOUDFLARE_API_TOKEN` (read access to analytics is enough),
`CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_ZONE_ID`, and only reads. Exit 0 is within the thresholds; 2 means stop,
including any invocation that failed; 3 means it could not tell; 4 means there are 429 or 5xx answers to look at.
Only 0 is a pass. It cannot know whether a 429 hit a legitimate client or which answer was error 1027.

It says it could not tell when an answer reaches the row limit, when the answers at the edge and the invocations
differ by more than 20% and 5, when the daily total is sampled and above 80% of the threshold, or when data is
missing. It also says so when the Worker's own rows are sampled, because no failure seen then proves nothing. A
threshold already crossed still means stop. The daily total adds Workers and Pages Functions, which
share the quota. Cloudflare's analytics are sampled and arrive late, so they are estimates. Neither this script,
the rate limit binding nor the burst guard is a hard cap.

The CPU rule is strict on little traffic: with fewer than 100 requests the P99 is close to the maximum. The debug
Worker showed a P99 of 14.6 ms over 938 requests in one day, above the 10 ms limit. The limit stands for the Free plan. The maintainer's
account is on Workers Paid, so production follows the section below, including its commands. Because sampled rows give exit 3 unless there is a stop, a healthy window may never
return 0.

**Stop and roll back.** From `mcp/`. After the first deploy there is no earlier version, so stopping means removing
the Worker:

```bash
pnpm exec wrangler delete --config wrangler.production.jsonc --env ""
```

Then confirm that the Worker, the custom domain and the DNS record of that exact name are gone, and delete its
certificate. From the second deploy on, go back without removing anything. List the deployments, pick the id of the
version to return to and name it:

```bash
pnpm exec wrangler deployments list --config wrangler.production.jsonc --env ""
```

```bash
pnpm exec wrangler rollback VERSION_ID --config wrangler.production.jsonc --env ""
```

Without an id, `rollback` takes the previous deployment, which can be the same code without a secret. Run the check
again from the commit of that version.

Once a published plugin points here, removing the address breaks it.

**Domain challenge.** Set the portal token as a secret, at its own approval, so that later deploys keep it. Do it
only while the Worker is deployed: without it, Wrangler offers to create an empty Worker with this name, and the
answer is `n`.

```bash
pnpm exec wrangler secret put OPENAI_CHALLENGE_TOKEN --config wrangler.production.jsonc --env ""
```

## Production on Workers Paid (deployed 2026-12-26)

`mcp/wrangler.production.paid.jsonc` is the production file plus `limits.cpu_ms: 100`. The Worker, address, rate
limit, origins and code are the same, and observability stays off. **The maintainer contracted Workers Paid and deployed this
file on 2026-12-26.** The Free thresholds, including the 10 ms rule, are unchanged; the preflight is stricter on both
plans and now needs billing read access.

**Why 100 ms.** The default on Paid is 30 s of CPU per request. The largest request sampled on the temporary debug
address used about 30 ms, so 100 ms leaves room for a cold start and still bounds what one request can cost. A
request above it fails with error 1102. Cloudflare applies the limit only on its own network, so local tests do not
exercise it.

**Criterion, separate from the Free one, approved by the maintainer on 2026-12-26.** Stop and roll back on any failed
invocation or exceeded resources, on CPU P99 above 50 ms, on more than 300,000 account requests in one UTC day, or on
more than 8 million requests or 24 million CPU ms in the last 31 days (80% of what a period includes). The 31 days
are never shorter than the current billing period, so no start date is typed by hand. Missing or cut data is never a
pass, and neither are sampled rows of the Worker or sampled totals above 80% of a limit. Sampled rows give exit 3
unless there is a stop, so a healthy window may never return 0.

```bash
bash scripts/deploy-mcp-production.sh --plan paid --dry-run
```

```bash
CONFIRM_PRODUCTION_DEPLOY=dump-this-mcp.gripp.link bash scripts/deploy-mcp-production.sh --plan paid
```

```bash
python3 -I scripts/mcp-production-watch.py --plan paid --since 2030-01-01T00:00:00Z
```

The watch does not check which plan the account is on. After a cancellation, run it with `--plan free`.

**Preflight.** The token also needs read access to billing, on both plans. `--plan paid` goes on only with a
subscription whose rate plan identifier is exactly `workers_paid`, as read from the subscriptions list after
contracting; any other identifier is refused. Without `--plan paid` it refuses any subscription that is not expired and
either has a price or names Workers, so on this account the Free route refuses. It cannot undo a plan change made
between the reading and the upload.

**What the watch can and cannot see.** With `--plan paid` it also reads the limits the API declares for both datasets
and gives exit 3 unless one query can cover 31 days of history (on 2026-12-26: 90 days kept, 32 per query). That is
the query window, not proof that every day has rows: it prints the first day that has them. Analytics rows can be
sampled; Cloudflare says [sampling is not used on small volumes](https://developers.cloudflare.com/analytics/graphql-api/sampling/)
without giving a number, and a sampled Worker row still gives exit 3.

**Cost.** From the [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/): a minimum of US$ 5 a
month per account, with 10 million requests and 30 million CPU ms included, then US$ 0.30 per million requests and
US$ 0.02 per million CPU ms. Monthly total for this Worker alone, before taxes and other products:

| Requests a month | 5 ms average | 25 ms average | every request at 100 ms |
|---|---|---|---|
| 100,000 | US$ 5.00 | US$ 5.00 | US$ 5.00 |
| 1 million | US$ 5.00 | US$ 5.00 | US$ 6.40 |
| 10 million | US$ 5.40 | US$ 9.40 | US$ 24.40 |

The averages are assumptions, not measurements: 5 ms for mostly warm traffic, 25 ms for mostly cold starts.
**US$ 5 is not a ceiling, and the rate limit is not one either.** The limit of 600 a minute was not shown to hold (see
[protocol and limits](#protocol-and-limits)). As an example, one address sustaining 14 requests a second for a month at
2 ms each would cost about US$ 14; more requests or more CPU cost more. Assume that rejected requests are billed, since they run the Worker.

**What the plan changes for the whole account.** The subscription and its usage cover every Worker and Pages
Function in it. Versions already deployed keep their limits until they are deployed again, and then get the paid
default. A [spending limit](https://developers.cloudflare.com/workers/platform/spend-management/) is not an exact
maximum and, when reached, rejects invocations of **all** Workers in the account, so none is configured here.
Cancelling also applies to the whole account and takes effect at the
[end of the billing period](https://developers.cloudflare.com/billing/manage/cancel-subscription/), without a refund
of the unused time. What happens then to a Worker that declares `cpu_ms` was not tested.

**First day, 2026-12-26, commit `a57d699`.** Every `scripts/mcp-verify.py` check passed except the burst one: four tools, the 17 items equal to the
checkout with their SHA-256, and the refused calls passed, and none of the 115 burst requests got a 429, and
a later burst of 700 requests in about 50 seconds got 700 answers 200. No failure showed in the sampled readings taken.
CPU P99, sampled, was 25.7 ms in the first reading and 15.3 ms one hour later. The watch gave **`UNKNOWN`** both times,
so this is not a pass and P99 is unproven. The 6 and 24 hour readings follow.

**6 and 24 hour readings.** The window starts just after the burst, on 2026-12-26 at 18:53Z. At 6 hours: 224
invocations, 0 errors, CPU P99 27.5 ms. At 24 hours, read on 2026-12-27 at 18:12Z (about 23 hours of window): 592
invocations, 0 errors, no exceeded resources, CPU P99 26.6 ms (limit 50 ms) and a largest sample interval of 5. The account-wide request
and CPU totals stayed far below the thresholds; the 31 day query had rows only from 2026-12-25. No stop threshold was reached. Both readings gave **`UNKNOWN`** because the rows are sampled, so neither is a
pass. They measure the version deployed before the domain challenge secret.

**Edge answers in that window**, from read-only aggregates by path, method and status, all estimates: 122 answers 200,
11 of 202, 28 of 403, 454 of 404 and 5 of 405.

| Status | Method and path | Count | Stopped by |
|---|---|---|---|
| 403 | `POST /` | 24 | a managed WAF rule |
| 403 | `GET`, another path | 1 | Browser Integrity Check |
| 403 | `POST /mcp` | 3 | no security product recorded |
| 404 | `GET`, other paths | 373 | none |
| 404 | `GET /` | 57 | none |
| 404 | `GET /.well-known/*` | 15 | none |
| 404 | `GET /mcp/*` | 6 | none |
| 404 | `GET /favicon.ico` and `POST /` | 3 | none |
| 405 | `GET /mcp` | 5 | none |

The check before each reading (1, 6 and 24 hours) sends one request with an unlisted `Origin`, and the tail recorded one
403 each time, so the three `POST /mcp` answers 403 are compatible with that check. That does not exclude a refused
legitimate client that the sample missed: in the hour of the 24 hour check the edge shows 23 successful `POST /mcp`
where the tail recorded 24. Who sent the other requests is unknown.

The zone's managed WAF rules and Browser Integrity Check do apply to this hostname, against the requirement above that
such rules leave the address open. The blocks recorded in this window were outside `/mcp`; whether those rules can
refuse a legitimate call to `/mcp` was not verified, and no rule was changed.

**Domain challenge, 2026-12-27.** The `OPENAI_CHALLENGE_TOKEN` secret was set on the deployed Worker, with no code
deploy; setting it created version `2f7c0437-82fb-4c29-894c-d322b120072b`. The challenge path answered 200 with the
portal value byte for byte, `scripts/mcp-verify.py` had 0 failures with the 17 items, and one successful
recommendation answered with snapshot `1df7265e0f82` and commit `a57d699`. That is a smoke test, not a monitoring
window.

**Deploy gate, each step with its own approval.**

1. Merge, CI green on `main`, and the maintainer approves the Paid criterion above.
2. `--plan paid --dry-run`, then the preflight alone, which only reads:
   `python3 -I scripts/mcp-production-preflight.py --plan paid`.
3. Deploy with `--plan paid` from that commit, in a terminal. If Wrangler asks to replace anything, type `n`.
4. From `mcp/`, open `wrangler tail` for this Worker before the tests. It streams invocations and their outcome
   (`ok`, `exceededCpu`, `exception`) and [stores nothing](https://developers.cloudflare.com/workers/observability/logs/real-time-logs/);
   at high volume it samples and drops messages. It shows request headers and location data on screen, so do not save
   it to a file.

```bash
pnpm exec wrangler tail --config wrangler.production.paid.jsonc --env "" --format json
```

5. From the root of the deployed commit, run the check without `--burst`, then with it.
6. Read the watch with `--plan paid` right after. Exit 4 can happen there, if the burst got 429 answers. Before
   the readings after 1, 6 and 24 hours, run the check without `--burst` and set `--since` to just after the burst.

**Accepting the first window.** Exit 0 is a pass. If the only reason for exit 3 is sampling, it is still not a pass:
the maintainer decides with the check and the tail outcomes in hand, and CPU P99 stays unproven. The documentation of
the tail does not list CPU time per invocation. If the events carry none, proving it means turning Workers Logs on for a
limited window, which stores the caller address for 7 days, changes what is recorded and needs its own approval.

**Alerts.** None is configured by these files. A usage or budget email alert on the billing page only warns. A spending
limit stops every Worker in the account, so it is not recommended.

**Rollback.** All these commands run from `mcp/`. On a first deploy there is no earlier version, so stopping means
deleting this Worker only, then confirming that the Worker, the custom domain and the DNS record are gone and deleting
its certificate. It does not cancel the subscription.

```bash
pnpm exec wrangler delete --config wrangler.production.paid.jsonc --env ""
```

From the second deploy on, go back without removing anything:

```bash
pnpm exec wrangler deployments list --config wrangler.production.paid.jsonc --env ""
```

```bash
pnpm exec wrangler rollback VERSION_ID --config wrangler.production.paid.jsonc --env ""
```

Do not go back to a commit older than this section, whose script does not check the plan, nor to a version uploaded
without `cpu_ms`.
