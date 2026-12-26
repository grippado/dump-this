#!/usr/bin/env python3
import argparse
import hashlib
import json
import sys
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ["list_catalog", "search_catalog", "get_catalog_item", "recommend_combinations"]
BURST_REQUESTS = 115


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def digest(entry):
    return hashlib.sha256(canonical({k: v for k, v in entry.items() if k != "itemSha256"}).encode("utf-8")).hexdigest()


class Server:
    def __init__(self, url):
        self.url = url
        self.next_id = 0

    def send(self, url, data=None, extra=None):
        headers = {"user-agent": "dump-this-verify/1", "accept": "application/json, text/event-stream"}
        if data is not None:
            headers["content-type"] = "application/json"
        headers.update(extra or {})
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers), timeout=30) as response:
                return response.status, response.read().decode("utf-8")
        except urllib.error.HTTPError as error:
            return error.code, error.read().decode("utf-8", "replace")

    def post(self, method, params, extra=None):
        self.next_id += 1
        return self.send(self.url, json.dumps({"jsonrpc": "2.0", "id": self.next_id, "method": method, "params": params}).encode("utf-8"), extra)

    def rpc(self, method, params):
        status, body = self.post(method, params)
        if status != 200:
            raise SystemExit(f"mcp-verify: {method} answered {status}: {body[:200]}")
        if not body.lstrip().startswith("{"):
            body = next(line[5:] for line in body.splitlines() if line.startswith("data:"))
        return json.loads(body)["result"]

    def call(self, name, arguments):
        return self.rpc("tools/call", {"name": name, "arguments": arguments})


def latest(items):
    newest = {}
    for entry in items:
        number = tuple(int(part) for part in entry["version"].split("."))
        if entry["id"] not in newest or number > newest[entry["id"]][0]:
            newest[entry["id"]] = (number, entry["version"])
    return sorted((name, version) for name, (_, version) in newest.items())


def main():
    parser = argparse.ArgumentParser(description="Check a deployed or local catalog server against this checkout.")
    parser.add_argument("url", help="full /mcp address")
    parser.add_argument("--commit", required=True, help="commit the server must report")
    parser.add_argument("--burst", action="store_true", help=f"also send {BURST_REQUESTS} quick requests and expect 429, which blocks this address for a while")
    args = parser.parse_args()

    snapshot = json.loads((ROOT / "marketplace/snapshot/v1.json").read_text(encoding="utf-8"))
    skill = json.loads((ROOT / "plugin.json").read_text(encoding="utf-8"))["version"]
    server = Server(args.url)
    failures = []

    def check(label, passed):
        print(f"{'ok  ' if passed else 'FAIL'} {label}")
        if not passed:
            failures.append(label)

    status, body = server.send(args.url.removesuffix("/mcp") + "/")
    check("the root answers 404 not found", (status, body) == (404, "not found"))

    tools = server.rpc("tools/list", {})["tools"]
    check("four tools", [t["name"] for t in tools] == TOOLS)
    check("every tool is read-only", all(t["annotations"]["readOnlyHint"] is True and t["annotations"]["destructiveHint"] is False for t in tools))

    check("refuses an unlisted Origin", server.post("tools/list", {}, {"origin": "https://example.com"})[0] == 403)

    listed, cursor, pages = [], None, []
    while len(pages) <= len(snapshot["items"]):
        page = server.call("list_catalog", {"limit": 20, **({"cursor": cursor} if cursor else {})})["structuredContent"]
        pages.append(page)
        listed += page["items"]
        cursor = page.get("nextCursor")
        if not cursor:
            break
    expected = latest(snapshot["items"])
    check(f"list_catalog returns the {len(expected)} latest items of the checkout", sorted((i["id"], i["version"]) for i in listed) == expected)
    check(f"the snapshot is {snapshot['snapshotId'][:12]}", all(p["snapshotId"] == snapshot["snapshotId"] for p in pages))
    check("deployment.commit is the expected one", all(p.get("deployment") == {"commit": args.commit} for p in pages))

    matching = 0
    for entry in snapshot["items"]:
        answer = server.call("get_catalog_item", {"id": entry["id"], "version": entry["version"], "skillVersion": skill})
        item = (answer.get("structuredContent") or {}).get("item")
        matching += item == entry and digest(item) == entry["itemSha256"]
    check(f"{matching} of {len(snapshot['items'])} items equal the checkout and their SHA-256", matching == len(snapshot["items"]))

    for label, name, arguments, message in [
        ("unpublished version", "get_catalog_item", {"id": "pack-ledger", "version": "99.0.0", "skillVersion": skill}, "This version is not published"),
        ("incompatible skill version", "get_catalog_item", {"id": "pack-ledger", "version": "1.0.0", "skillVersion": "1.5.0"}, "This version needs a skill from"),
        ("recommendation without recipe or goal", "recommend_combinations", {"skillVersion": skill}, "Send a recipe or at least one goal"),
    ]:
        result = server.call(name, arguments)
        check(f"refuses {label}", result.get("isError") is True and message in result["content"][0]["text"])

    styles = server.call("search_catalog", {"kind": "style", "tags": ["announce"]})["structuredContent"]
    check("style search for announce is empty and hints at the Signal pack", styles["total"] == 0 and "pack-signal" in styles.get("hint", ""))
    anything = server.call("search_catalog", {"tags": ["announce"]})["structuredContent"]
    check("search for announce finds the Signal pack", "pack-signal" in [item["id"] for item in anything["items"]])

    if args.burst:
        with ThreadPoolExecutor(max_workers=20) as pool:
            statuses = list(pool.map(lambda _: server.post("tools/list", {})[0], range(BURST_REQUESTS)))
        check(f"burst of {BURST_REQUESTS}: {statuses.count(200)} passed and {statuses.count(429)} got 429", statuses.count(429) > 0 and set(statuses) <= {200, 429})

    print(f"mcp-verify: {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (urllib.error.URLError, TimeoutError, KeyError, IndexError, TypeError, ValueError, StopIteration) as error:
        print(f"mcp-verify: could not finish, {type(error).__name__}: {error}")
        sys.exit(1)
