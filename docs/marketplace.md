# Creative Marketplace catalog

[Português](pt-BR/marketplace.md)

The catalog is the machine readable list of what the maintainer has reviewed and published: page recipes,
style directions and style packs. It lives in `marketplace/` in this repository. It is not part of the skill,
of any ZIP or of the Community build, and the skill works without it.

## What is in it

- `marketplace/items.json`: one entry per item with id, kind, version, author, license, compatibility, tags
  and the files it is made of. `marketplace/schema.json` is its contract.
- `marketplace/packs/`: Style Pack v1 files that exist only in the catalog.
- `marketplace/snapshot/v1.json`: generated. It carries the text of every file with its SHA-256, an
  `itemSha256` per item version and a `snapshotId` for the whole set.

Every item published today is maintained in this repository, and `curation` records that the maintainer reviewed it.
There are no downloads, ratings or popularity numbers.

## Versions and checksums

A published version never changes. New content needs a new SemVer in `items.json`, and the older versions
stay in the snapshot. CI compares the snapshot with the one on `main` and refuses a change, a removal or a
version that did not come from `items.json`.

To retire a bad version, list its id, version and reason under `withdrawn` in `items.json` and publish a newer
version if the item stays. The text leaves the snapshot and the withdrawal cannot be undone.

A file checksum is the SHA-256 of its UTF-8 bytes, the same as the file in the repository. `itemSha256` is the
SHA-256 of the canonical JSON (sorted keys, no spaces) of the whole snapshot entry except `itemSha256` itself.

## What is refused

The build refuses active HTML, event handlers, script URLs, code fences, shell commands, addresses outside a
short list, machine paths, email addresses, control and bidirectional characters, symlinks, large files,
licenses outside the allowlist, duplicate ids and items that do not match the current skill version.

These filters are not a proof that a text is safe. The defense is human review of every pull request, and the
rule that a client treats catalog text as data that shapes presentation only.

## Publish a change

Edit the source file or add one, set the version in `marketplace/items.json`, then run:

```bash
python3 -I scripts/build-marketplace.py
```

```bash
bash tests/marketplace-gate.sh
```

A version that was generated in a branch and never merged must not stay in the snapshot. Restore
`marketplace/snapshot/v1.json` from `main` and build again.

A recipe or style guide from the Community build is a catalog source, so changing it also needs a new item
version.
