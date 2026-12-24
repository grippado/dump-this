# Security

`dump-this` generates HTML and instructions for an AI agent. The skill runs no server and sends nothing by
itself. It has no analytics and asks for no credentials. The repository also holds the source of an optional,
read-only catalog server in `mcp/`, which has no production deployment; a temporary debug address may answer
during test windows. See [`docs/catalog-server.md`](docs/catalog-server.md).
An optional build of the plugin can point to that server: [`docs/openai-edition.md`](docs/openai-edition.md).
That build calls the server when you ask for the catalog or name the feelings a page should carry. What is sent
is listed in [`docs/privacy.md`](docs/privacy.md#optional-catalog-server-openai-edition).

Report a vulnerability privately through GitHub's "Report a vulnerability" in the Security tab of this
repository, with the files involved and how to reproduce it. Do not open a public issue for it.

In scope: instructions in the skill that could make an agent leak private content, publish to an
unintended destination, or follow text hidden in a style pack; the style pack validator; the catalog builder, its snapshot and the
catalog server; the install manifests.
