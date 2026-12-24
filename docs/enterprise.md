# Enterprise and internal publishing

Enterprise is a delivery and audience overlay, not a page type or a style level. The requested
specialist and style still determine the page. Ask for it explicitly, or say that the material must
stay inside the company:

```text
Create an enterprise incident report for the security team. It must stay inside the company.
```

## What the skill does in this mode

- Uses only company material you are allowed to use and the audience is allowed to read, and keeps
  secrets, tokens and session cookies out of the page, links and file names.
- Offers only destinations that pass the organization boundary: a native publisher in the active work
  account whose audience matches the readers, or a self-hosted publisher whose adapter confirms an
  organization-owned origin protected by SSO or VPN.
- Never falls back to a personal host, a consumer account, a public Site or an unapproved hosted
  artifact. With no approved destination it keeps the HTML in your workspace and asks where the
  organization allows delivery.
- Never asks you to paste credentials into chat, and keeps third-party requests and analytics out of
  internal pages unless the organization approves them.
- A hidden or unlisted page is not access control.

## Native publishers

Claude for Work (Team and Enterprise) artifacts are shared inside the organization. A new ChatGPT
Site is private by default, and Enterprise public publishing needs workspace permission. The skill
confirms the active account and the audience the platform reports before it says a page is
published.

## Self-hosted publishers

The skill ships an adapter for [dumps](https://github.com/grippado/dumps). Its setup, SSO or VPN
protection, admin authentication and the separation of artifact and admin origins are described in
the dumps documentation, and the rules the skill follows are in
[`publishers/dumps-enterprise.md`](../skills/dump-this/publishers/dumps-enterprise.md). Keep
organization hostnames, keys and policies in managed local configuration, not in a public repository.

The full rules are in [`recipes/enterprise.md`](../skills/dump-this/recipes/enterprise.md).
