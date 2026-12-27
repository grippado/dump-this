# Privacy

[Português](pt-BR/privacy.md) | Last updated: 2026-12-27

This page describes what dump-this does with data. It covers the dump-this skill, its two builds (the full plugin and the Community build) and the optional catalog server of the OpenAI edition. It does not cover the AI assistant or the services you use around it.

## Summary

The skill in dump-this does not collect data. The only calls it can make on your behalf, in the OpenAI edition, are described under
[Optional catalog server](#optional-catalog-server-openai-edition). That server runs on Cloudflare under the maintainer's account, so
network data about those calls reaches Cloudflare and can be seen by the maintainer, as described there. By default the skill sends no copy of your requests, files or pages to the author, and it has no account system, analytics or telemetry. A page leaves your assistant only when you explicitly choose a destination. Then the operator of that destination receives and processes it, and that operator can be you, a third party or the maintainer of this project.

## What dump-this is

dump-this is a skill: Markdown and JSON instructions that your AI assistant reads. The full plugin also carries two small Python helpers (`mixxed-feel/sample.py` and `mixxed-feel/validate.py`) that run on your own machine. Neither imports a network module, and a check in this repository fails if one does.

## What it reads and writes

- It reads what you give the assistant for the page: your request, the conversation, and any files or images you attach. This can contain personal data, depending on what you provide.
- It writes one HTML file. dump-this itself stores nothing. The file lives where your assistant saves it, or where you publish it, and you can open, edit or delete it.

## Full plugin and Community build

- **Full plugin:** can also deliver to a publisher you choose, such as a Dumps server through the `dumps` command line or connector (the server can be yours, a third party's or one the maintainer operates), and has a local image preparation step and the Mixxed Feel helpers above. A page it generates may load one library from a public CDN pinned to an exact version, only when the page needs one. When someone opens such a page, their browser requests that CDN. The recipe prefers no library.
- **Community build:** Markdown and JSON only, with no scripts. It tells the assistant to use no external library. The Community skill itself sends nothing to any external service. It offers only the plain HTML file, the Claude Artifact when the host is Claude, and ChatGPT Sites when the host is ChatGPT or Codex. The Artifact and the Site are native to those hosts: the host creates them in your own account under its own terms, and only if you choose that destination.

## Publishing is optional

The skill asks where to publish and does not publish on an ambiguous request, including one that only says to share. The HTML file is always an option. When you explicitly choose a destination, the page goes to that destination, and whoever operates it receives and processes the HTML under that service's own terms, privacy policy and access controls. If you choose an instance the maintainer operates, the maintainer receives the page as the operator of that destination, not through dump-this. dump-this adds no extra copy, tracker or second destination.

## Optional catalog server (OpenAI edition)

The OpenAI edition of the plugin can add a read-only catalog server of recipes and styles. It has been run by the maintainer at `https://dump-this-mcp.gripp.link/mcp` since 2026-12-26, on Cloudflare. No published release of dump-this includes the edition that calls it yet, but the address is public and anyone can call it. This section describes the server in [`mcp/`](catalog-server.md) as deployed.

- **What is sent:** the assistant calls the server when you ask to browse or search the catalog, choose an item from it, ask which combination fits, name
  feelings for a page or ask for Mixxed Feel or a creative direction. A request with only a named style does not
  call it. The call carries item ids, versions, the skill version, the kind of item, a page position and size, fixed tags, goals and feelings, and short design keywords. The skill instructs it never to send your conversation, files, content or anything about you. The server rejects other fields, but it cannot control what your assistant chooses to put in a keyword.
- **Purpose:** to return the public items you asked for and to limit abuse.
- **What the server keeps:** its code writes no request log, keeps no database, has no accounts or cookies and calls no other service. Workers Logs, Logpush and tail consumers are off for this Worker.
- **Who else processes data:** the server runs on Cloudflare, which processes network metadata such as the client address, keeps security and aggregate usage records under its own terms, and counts requests by address for one minute to limit them. To refuse bursts, the server also counts requests by address in 10 second windows; the address can stay in the memory of a running server instance until other addresses push it out or the instance ends, at most 1,000 at a time. When the call comes from a hosted assistant, the address is usually that service's, not yours.
- **What the maintainer can see:** through Cloudflare's dashboard and API, totals and sampled data about requests to this address, such as path, method, status and CPU time; Cloudflare's security views may also show client addresses. While testing or investigating a problem, the maintainer can also watch a live stream of requests (`wrangler tail`), which shows request headers, including the client address, and location data. That was done during checks on 2026-12-26 and 2026-12-27, and only outcome, status, method and timings were saved.
- **Retention:** this project sets no retention for Cloudflare's records, which follow Cloudflare's policy. On 2026-12-26 Cloudflare's analytics API declared 90 days for the Worker invocation totals. Retention of other Cloudflare data was not verified. This is not a promise that no logs exist.
- **Your control:** the catalog is optional. Turn the connection off or use the plain ZIP and the skill works with the files it carries.

## Your assistant and other services

The assistant that runs dump-this (for example Claude, ChatGPT or Codex) processes your conversation under its own terms and privacy policy. This page does not describe how those services handle data, so read their policies.

## Issues and contact

Questions go to [GitHub Issues](https://github.com/grippado/dump-this/issues). Issues are public and governed by GitHub's terms, so do not paste personal data, secrets or private content there. The author does not publish a personal email address for this project.

## Changes

This page is versioned with the repository. Its history shows every change.
