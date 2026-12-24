#!/usr/bin/env python3
import hashlib
import json
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_REL = Path("community/dump-this")
SKILL = Path("skills/dump-this")

EXCLUDE = {
    SKILL / "mixxed-feel/sample.py",
    SKILL / "mixxed-feel/validate.py",
    SKILL / "publishers/dumps-cli.md",
    SKILL / "publishers/dumps-connector.md",
    SKILL / "publishers/dumps-enterprise.md",
}

IMAGES_SHA = "52cee2c1fc775bced9ae2428d5fef91a879830a97fadc6a50298bbd38cc71c25"

IMAGES_COMMUNITY = """# Images the user provided

This build has no tool that can resize an image, strip its metadata or turn it into base64, and it must
not guess one. So it does not embed photos.

When the user gives images, treat them as content that belongs on the page:

- Say plainly, before building, that this build cannot embed the images, and that the full plugin can.
- Build the page with a `<figure>` where each image would go, with a visible note that the image is
  not included, an `alt` that describes what the user said about it, and a `<figcaption>`. Take names,
  places and dates only from what the user said.
- Never write, complete or repair base64 from memory, never invent an image address, never replace a
  photo with a drawing, and never fetch a private or signed-in address to get the picture.
- Do not say that a publisher forbids images. The limit here is this build.
"""

COMMON_SUBS = [
    (
        "Take the options for them from the sampler output you\n  are given; the seed reproduces those choices, not your prose.",
        "Take the options for them from the axis picks you\n  are given; the contract records those choices and does not reproduce them, and `seed` is `inline`.",
    ),
]

SUBS = {
    SKILL / "SKILL.md": [
        (
            "a Claude Artifact, ChatGPT Sites, a self-hosted publisher the user has installed, or just the HTML file.",
            "a Claude Artifact, ChatGPT Sites, or just the HTML file.",
        ),
        (
            "In enterprise mode, publish only to a verified organization-owned self-hosted destination using its\napproved configuration, or to an authorized native publisher in the active organization account\nwhen its access controls match the intended audience.",
            "In enterprise mode, publish only to an authorized native publisher in the active organization account\nwhen its access controls match the intended audience.",
        ),
    ],
    SKILL / "recipes/base.md": [
        (
            "If a library is truly needed, load it from a major CDN pinned to an exact\n  version (for example `https://cdn.jsdelivr.net/npm/chart.js@4.4.6`). Prefer no library.",
            "Use no external library: write the small amount of JS and SVG the page needs inline.",
        ),
    ],
    SKILL / "recipes/publishing.md": [
        (
            "| [`dumps-cli.md`](../publishers/dumps-cli.md) | A `dumps` command exists on this machine (optional self-hosted server). |\n| [`dumps-connector.md`](../publishers/dumps-connector.md) | The harness exposes a dumps `publish_page` tool. Only when the user picks or names it. |\n",
            "",
        ),
        (
            "A self-hosted adapter that ships its own enterprise rules lists them in its own folder entry, such as\n[`dumps-enterprise.md`](../publishers/dumps-enterprise.md).\n\n",
            "",
        ),
        (
            "| `dumps` | The `dumps-cli` adapter, after verifying its configured destination is the intended one. |\n",
            "",
        ),
        (
            "A native publisher exposed in the current harness. Otherwise a verified self-hosted adapter. If neither is available, the HTML file.",
            "A native publisher exposed in the current harness. Otherwise the HTML file.",
        ),
        (
            "The dumps connector is never part of this resolution, under any value: it needs the user to pick or\nname it.\n\n",
            "",
        ),
    ],
    SKILL / "recipes/enterprise.md": [
        (
            "audience. A self-hosted publisher is allowed only through an adapter that can confirm the\norganization-owned origin and its access protection. See [`publishing.md`]",
            "audience. See [`publishing.md`]",
        ),
        (
            "boundary are verified. If neither a verified native publisher nor an approved self-hosted adapter is\navailable, keep",
            "boundary are verified. If no verified native publisher is\navailable, keep",
        ),
    ],
    SKILL / "recipes/mixxed-feel.md": [
        (
            "1. Take a seed from the user, or make a short one of 4 to 64 letters, digits, `-` or `_`. The same seed and\n   the same inputs give the same choices from the sampler.\n2. Get the choices. With Python available, run the sampler that sits beside this skill (the path is relative to this file):\n\n   ```bash\n   python3 ../mixxed-feel/sample.py --primary calm --secondary trust --intensity 3 --recipe report \\\n     --seed spring-1 --id demo --intent \"<what the page is for>\" --audience \"<who reads it>\" \\\n     --concept \"<a short concept>\" --signature \"<one element made from the content>\"\n   ```\n\n   Add `--style classic --mode overlay` (or the style the user chose) for an overlay. The output is a\n   contract with the invariants, the ranges and one pick per open axis. If the sampler refuses, read why:\n   it refuses to vary an explicit style without an overlay request and refuses unknown feelings.\n   Without Python, read `../mixxed-feel/library.json`, take the options of the chosen feelings for the first\n   `2 + intensity` axes of `axisOrder`, choose one per axis, and say in the colophon that the sampler was not\n   used, so the seed does not reproduce the choices.\n",
            "1. This build has no seed and no sampler. The choices are made by reading, so they are recorded in the\n   page and not reproducible. Set the contract's `seed` to `inline`.\n2. Get the choices. Read `../mixxed-feel/library.json`, take the options of the chosen feelings for the first\n   `2 + intensity` axes of `axisOrder`, choose one per axis, and say in the colophon that the choices were\n   made inline. Refuse to vary an explicit style unless the user asked for an overlay, and refuse feelings\n   that are not in the library.\n",
        ),
        (
            "End the page with one line: the feelings, the intensity, the seed and the concept. For example: \"Mixxed\nFeel: calm and trust, intensity 3, seed spring-1, concept quiet ledger.\"",
            "End the page with one line: the feelings, the intensity, that the choices were made inline, and the\nconcept. For example: \"Mixxed Feel: calm and trust, intensity 3, chosen inline, concept quiet ledger.\"",
        ),
        (
            "## What is not here\n",
            "## What this build does not have\n\nThe Python sampler, the seed that reproduces the choices and the contract validator exist only in the full\nplugin. They are not in this build, and nothing here is equivalent to them: the same request can give\ndifferent choices on another run.\n\n## What is not here\n",
        ),
    ],
    SKILL / "recipes/specialists.md": [
        (
            "Feelings\nnamed together with an explicit style or pack mean an overlay on that style, because the sampler never varies a\nchosen style without it.",
            "Feelings\nnamed together with an explicit style or pack mean an overlay on that style, because a chosen style is never\nvaried without it.",
        ),
        (
            "**Creative route.** The rest of this file: the sampler of `mixxed-feel.md`, then the Director",
            "**Creative route.** The rest of this file: the inline axis picks of `mixxed-feel.md`, then the Director",
        ),
        (
            "is the text of `../mixxed-feel/schema.json`, the sampler output from `mixxed-feel.md` (feelings,\n   intensity, seed, the open axes and their options) and the line",
            "is the text of `../mixxed-feel/schema.json`, the axis picks from `mixxed-feel.md` (feelings,\n   intensity, the open axes and their options), the line \"set `seed` to `inline`\" and the line",
        ),
        (
            "0. Run the sampler first, as `mixxed-feel.md` says, so the Director gets the open axes and their options.",
            "0. Pick the open axes first, as `mixxed-feel.md` says, so the Director gets the open axes and their options.",
        ),
        (
            "Save it to a scratch file and check it with `python3 ../mixxed-feel/validate.py <file>`. Without\n   Python, read it against `../mixxed-feel/schema.json` by hand. If it does not validate",
            "Read it against `../mixxed-feel/schema.json` by hand. If it does not validate",
        ),
        (
            "1. Director: send the brief and the sampler output.",
            "1. Director: send the brief and the axis picks.",
        ),
        (
            "then stop and use the sampler output directly.",
            "then stop and use the axis picks directly.",
        ),
        (
            "The seed reproduces the degrees of freedom the sampler chose and the contract records. It does not make the\nmodel's text deterministic.",
            "In this build nothing reproduces the choices: they are made inline and the contract records them with `seed`\nset to `inline`. A seeded sampler exists only in the full plugin.",
        ),
    ],
}

SPEC_SUBS = {
    "dump-style-mixxed-feel.md": [
        (
            "the director fixes the degrees of freedom and the seed reproduces them.",
            "the director fixes the degrees of freedom and the contract records them.",
        ),
    ],
    "dump-composer.md": [
        (
            "State the feelings, intensity and seed in the page colophon.",
            "State the feelings and intensity in the page colophon.",
        ),
    ],
    "dump-art-director.md": COMMON_SUBS,
}

README = """# dump-this, Community build

dump-this turns a request, a file or the current conversation into one polished, self-contained HTML
page, made the way a specialist would make it. It picks the specialist the job needs (report, story,
slides, dashboard, doc, comparison, changelog or landing) and sets how far to push the design from your
own words: classic, refined, bold or avant-garde.

This is the Community build. It is made only of Markdown and JSON: the skill, seventeen specialist guides
(eight for page types, six for visual directions, and a Director, a Composer and a Critic), the Mixxed Feel
library and the Style Pack v1 contract. It has no scripts, no server, no account, no credentials and no
analytics. The only thing it writes is HTML, and it asks where to deliver it before anything leaves the
conversation.

What is different from the full plugin, which is a separate product:

- Mixxed Feel is described in prose and its choices are made by reading the library inline. The seeded
  Python sampler and the contract validator exist only in the full plugin, so a Community page cannot be
  reproduced from a seed.
- Images you provide are not embedded. The page says where each one would go.
- Publishing goes through the Claude Artifact, ChatGPT Sites or the plain HTML file. Self-hosted
  publishers are part of the full plugin.

Install the Community build or the full plugin, not both: they ship the same skill and the same agents
under the same names.

Source and the full plugin: https://github.com/grippado/dump-this. Licensed under MIT.

Privacy: https://github.com/grippado/dump-this/blob/main/docs/privacy.md
Terms: https://github.com/grippado/dump-this/blob/main/docs/terms.md
Support: https://github.com/grippado/dump-this/blob/main/docs/support.md
"""


def sha(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def sub_once(text, old, new, where):
    n = text.count(old)
    if n != 1:
        sys.exit(f"build-community: {where}: expected 1 match, found {n} for: {old[:70]!r}")
    return text.replace(old, new)


def build(out):
    version = json.loads((ROOT / "plugin.json").read_text(encoding="utf-8"))["version"]
    files = {}
    for p in sorted((ROOT / SKILL).rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(ROOT)
        if rel in EXCLUDE:
            continue
        files[rel] = p.read_bytes()
    for p in sorted((ROOT / "agents").glob("*.md")):
        files[p.relative_to(ROOT)] = p.read_bytes()
    for rel, subs in SUBS.items():
        t = files[rel].decode("utf-8")
        for old, new in subs:
            t = sub_once(t, old, new, str(rel))
        files[rel] = t.encode("utf-8")
    for base in (SKILL / "specialists", Path("agents")):
        for name, subs in SPEC_SUBS.items():
            rel = base / name
            t = files[rel].decode("utf-8")
            for old, new in subs:
                t = sub_once(t, old, new, str(rel))
            files[rel] = t.encode("utf-8")
    images = SKILL / "recipes/images.md"
    if sha(files[images].decode("utf-8")) != IMAGES_SHA:
        sys.exit("build-community: skills/dump-this/recipes/images.md changed: review the Community replacement, then update IMAGES_SHA")
    files[images] = IMAGES_COMMUNITY.encode("utf-8")
    result = dict(files)
    result[Path("LICENSE")] = (ROOT / "LICENSE").read_bytes()
    result[Path("README.md")] = README.encode("utf-8")
    result[Path(".claude-plugin/icon.png")] = (ROOT / ".claude-plugin/icon.png").read_bytes()
    root_manifest = json.loads((ROOT / "plugin.json").read_text(encoding="utf-8"))
    catalog = json.loads((ROOT / "catalog.json").read_text(encoding="utf-8"))
    manifest = {
        "name": "dump-this",
        "displayName": "dump-this",
        "version": version,
        "description": "Create polished, self-contained HTML pages with specialist recipes and style levels. Markdown and JSON only, no scripts or servers.",
        "author": root_manifest["author"],
        "homepage": root_manifest["homepage"],
        "repository": root_manifest["repository"],
        "license": "MIT",
        "keywords": root_manifest["keywords"],
        "documentationUrl": catalog["documentationUrl"],
        "supportUrl": catalog["supportUrl"],
        "privacyPolicyUrl": catalog["privacyPolicyUrl"],
        "termsOfServiceUrl": catalog["termsOfServiceUrl"],
    }
    result[Path(".claude-plugin/plugin.json")] = (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    for rel, data in result.items():
        dest = out / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)


def tree(path):
    return {p.relative_to(path): p.read_bytes() for p in sorted(path.rglob("*")) if p.is_file()}


def main():
    target = ROOT / OUT_REL
    if "--check" in sys.argv:
        with tempfile.TemporaryDirectory() as tmp:
            fresh = Path(tmp) / "dump-this"
            build(fresh)
            want = tree(fresh)
        have = tree(target) if target.is_dir() else {}
        bad = [str(k) for k in sorted(set(want) | set(have)) if want.get(k) != have.get(k)]
        for b in bad:
            print(f"drift: {OUT_REL}/{b}")
        return 1 if bad else 0
    if target.exists():
        shutil.rmtree(target)
    build(target)
    return 0


if __name__ == "__main__":
    sys.exit(main())
