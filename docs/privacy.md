# Privacy

[Português](pt-BR/privacy.md) | Last updated: 2026-12-24

This page describes what dump-this does with data. It covers the dump-this skill and its two builds, the full plugin and the Community build. It does not cover the AI assistant or the services you use around it.

## Summary

dump-this does not collect data. By default the skill sends no copy of your requests, files or pages to the author, and it has no account system, analytics or telemetry. A page leaves your assistant only when you explicitly choose a destination. Then the operator of that destination receives and processes it, and that operator can be you, a third party or the maintainer of this project.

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

## Your assistant and other services

The assistant that runs dump-this (for example Claude, ChatGPT or Codex) processes your conversation under its own terms and privacy policy. This page does not describe how those services handle data, so read their policies.

## Issues and contact

Questions go to [GitHub Issues](https://github.com/grippado/dump-this/issues). Issues are public and governed by GitHub's terms, so do not paste personal data, secrets or private content there. The author does not publish a personal email address for this project.

## Changes

This page is versioned with the repository. Its history shows every change.
