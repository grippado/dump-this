#!/usr/bin/env python3
import argparse
import fnmatch
import http.client
import json
import os
import sys
import urllib.parse
import urllib.request

API = "https://api.cloudflare.com/client/v4"
ZONE = "gripp.link"
DEFAULT_NAME = "dump-this-mcp"
DEFAULT_HOST = "dump-this-mcp.gripp.link"
PAID_RATE_PLAN_IDS = ("workers_paid",)


class Refused(Exception):
    pass


def complete(get, path):
    answer = get(path)
    if answer.get("success") is not True or not isinstance(answer.get("result"), list):
        raise Refused(f"could not read {path.split('?')[0].rsplit('/', 1)[-1]}")
    info = answer.get("result_info") or {}
    size = len(answer["result"])
    pending = info.get("cursor") or (info.get("cursors") or {}).get("after")
    full = "total_count" not in info and "per_page" in info and size >= info["per_page"]
    if pending or full or info.get("total_count", size) != size or info.get("total_pages", 1) > 1:
        raise Refused(f"the list of {path.split('?')[0].rsplit('/', 1)[-1]} is not complete")
    return answer["result"]


def billed(item):
    plan = item.get("rate_plan") or {}
    label = f"{plan.get('id', '')} {plan.get('public_name', '')}".lower()
    return "workers" in label or item.get("price") != 0


def check_plan(get, account, plan, known):
    subscriptions = complete(get, f"/accounts/{account}/subscriptions")
    if not subscriptions:
        raise Refused("the account lists no subscription at all, so the plan cannot be told")
    if plan == "paid":
        if not known:
            raise Refused("the identifier of Workers Paid is not recorded in PAID_RATE_PLAN_IDS yet")
        if not any((item.get("rate_plan") or {}).get("id") in known and item.get("state") in ("Paid", "Provisioned", "Trial") for item in subscriptions):
            raise Refused("no active Workers Paid subscription was found")
    elif any(billed(item) and item.get("state") != "Expired" for item in subscriptions):
        raise Refused("the account has a subscription that is billed or names Workers, so it may not be on the Free plan")


def state(get, account, name, host, plan="free", known=PAID_RATE_PLAN_IDS):
    zones = complete(get, f"/zones?name={ZONE}")
    if len(zones) != 1 or zones[0]["name"] != ZONE:
        raise Refused(f"the token does not see the zone {ZONE}")
    if zones[0]["account"]["id"] != account:
        raise Refused("CLOUDFLARE_ACCOUNT_ID is not the account of the zone")
    zone = zones[0]["id"]
    check_plan(get, account, plan, known)

    workers = [w for w in complete(get, f"/accounts/{account}/workers/scripts") if w["id"] == name]
    domains = [d for d in complete(get, f"/accounts/{account}/workers/domains") if d["hostname"] == host or d["service"] == name]
    records = [r for r in complete(get, f"/zones/{zone}/dns_records?name.exact={urllib.parse.quote(host)}&per_page=100") if r["name"] == host]
    routes = [r for r in complete(get, f"/zones/{zone}/workers/routes") if fnmatch.fnmatch(host, r["pattern"].split("://")[-1].split("/")[0])]

    if routes:
        raise Refused(f"a Worker route already covers {host}")
    if not workers and not domains and not records:
        return "free"
    if len(domains) != 1 or domains[0]["hostname"] != host or domains[0]["service"] != name:
        raise Refused(f"the Worker {name} and the address {host} are not bound only to each other")
    if not workers:
        raise Refused(f"a custom domain names the Worker {name}, which does not exist")
    if not domains[0].get("id") or not records or any((r.get("meta") or {}).get("origin_worker_id") != domains[0]["id"] for r in records):
        raise Refused(f"the DNS records of {host} are not the ones of that custom domain")
    return "ours"


def main():
    parser = argparse.ArgumentParser(description="Refuse a deploy that would take over a Worker, domain or DNS record. Read-only.")
    parser.add_argument("--name", default=DEFAULT_NAME)
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--plan", choices=("free", "paid"), default="free")
    args = parser.parse_args()
    token = os.environ.get("CLOUDFLARE_API_TOKEN")
    account = os.environ.get("CLOUDFLARE_ACCOUNT_ID")

    def get(path):
        request = urllib.request.Request(API + path, headers={"Authorization": f"Bearer {token}"})
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.load(response)

    try:
        if not token or not account:
            raise Refused("set CLOUDFLARE_API_TOKEN and CLOUDFLARE_ACCOUNT_ID, the same ones Wrangler will use")
        found = state(get, account, args.name, args.host, args.plan)
    except (Refused, OSError, http.client.HTTPException, KeyError, TypeError, ValueError) as error:
        print(f"mcp-preflight: refused, {error}", file=sys.stderr)
        return 1
    print(f"mcp-preflight: {args.name} and {args.host} are {'unused' if found == 'free' else 'already bound to each other'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
