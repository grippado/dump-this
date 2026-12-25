#!/usr/bin/env python3
import argparse
import datetime
import json
import os
import sys
import urllib.request
from pathlib import Path

API = "https://api.cloudflare.com/client/v4/graphql"
CPU_P99_MICROSECONDS = 10_000
ACCOUNT_REQUESTS_PER_DAY = 50_000
STAMP = "%Y-%m-%dT%H:%M:%SZ"

ACCOUNT_QUERY = """query($account: String!, $script: String!, $since: Time!, $midnight: Time!, $until: Time!) {
  viewer { accounts(filter: {accountTag: $account}) {
    worker: workersInvocationsAdaptive(limit: 1000, filter: {scriptName: $script, datetime_geq: $since, datetime_leq: $until}) {
      dimensions { status } sum { requests errors } quantiles { cpuTimeP50 cpuTimeP99 }
    }
    account: workersInvocationsAdaptive(limit: 1000, filter: {datetime_geq: $midnight, datetime_leq: $until}) {
      dimensions { scriptName } sum { requests }
    }
  } }
}"""

ZONE_QUERY = """query($zone: String!, $host: String!, $since: Time!, $until: Time!) {
  viewer { zones(filter: {zoneTag: $zone}) {
    edge: httpRequestsAdaptiveGroups(limit: 1000, filter: {clientRequestHttpHost: $host, datetime_geq: $since, datetime_leq: $until}) {
      count dimensions { edgeResponseStatus }
    }
  } }
}"""


class Unknown(Exception):
    pass


def query(token, text, variables):
    body = json.dumps({"query": text, "variables": variables}).encode("utf-8")
    request = urllib.request.Request(API, data=body, headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def rows(answer, group, name):
    if answer.get("errors"):
        raise Unknown(f"the analytics API answered errors: {answer['errors'][0].get('message', '?')}")
    return answer["data"]["viewer"][group][0][name]


def judge(account, zone):
    worker = rows(account, "accounts", "worker")
    everything = rows(account, "accounts", "account")
    edge = rows(zone, "zones", "edge")
    invocations = sum(r["sum"]["requests"] for r in worker)
    if invocations == 0:
        raise Unknown("no invocation of the Worker in the window, nothing to judge")
    exceeded = sum(r["sum"]["requests"] for r in worker if r["dimensions"]["status"] == "exceededResources")
    p99 = max(r["quantiles"]["cpuTimeP99"] for r in worker)
    today = sum(r["sum"]["requests"] for r in everything)
    statuses = {r["dimensions"]["edgeResponseStatus"]: r["count"] for r in edge}
    limited = statuses.get(429, 0)
    server_errors = sum(count for status, count in statuses.items() if status >= 500)

    print(f"invocations of the Worker: {invocations}, errors: {sum(r['sum']['errors'] for r in worker)}")
    print(f"exceeded resources (includes error 1102): {exceeded}")
    print(f"CPU P99: {p99 / 1000:.1f} ms (limit {CPU_P99_MICROSECONDS / 1000:.0f} ms)")
    print(f"account Worker requests since 00:00 UTC: {today} (limit {ACCOUNT_REQUESTS_PER_DAY})")
    print(f"edge answers by status: {dict(sorted(statuses.items()))}")

    stops = []
    if exceeded:
        stops.append("exceeded resources")
    if p99 > CPU_P99_MICROSECONDS:
        stops.append("CPU P99 above the limit" + (" (fewer than 100 invocations, so P99 is close to the maximum)" if invocations < 100 else ""))
    if today > ACCOUNT_REQUESTS_PER_DAY:
        stops.append("account requests above the limit")
    if limited:
        print(f"check by hand: {limited} answers were 429; stop if a legitimate client is confirmed among them")
    if server_errors:
        print(f"check by hand: {server_errors} answers were 5xx; error 1027 cannot be told apart here")
    return stops


def main():
    parser = argparse.ArgumentParser(description="Read Cloudflare aggregates and apply the stop thresholds. Read-only.")
    parser.add_argument("--since", help="start of the window, as 2030-01-01T00:00:00Z; default 24 hours ago")
    parser.add_argument("--script", default="dump-this-mcp")
    parser.add_argument("--host", default="dump-this-mcp.gripp.link")
    parser.add_argument("--fixture", help="read the two API answers from a JSON file instead of calling the API")
    args = parser.parse_args()
    try:
        if args.fixture:
            saved = json.loads(Path(args.fixture).read_text(encoding="utf-8"))
            account, zone = saved["account"], saved["zone"]
        else:
            missing = [n for n in ("CLOUDFLARE_API_TOKEN", "CLOUDFLARE_ACCOUNT_ID", "CLOUDFLARE_ZONE_ID") if not os.environ.get(n)]
            if missing:
                raise Unknown(f"set {', '.join(missing)}")
            token = os.environ["CLOUDFLARE_API_TOKEN"]
            now = datetime.datetime.now(datetime.timezone.utc)
            since = args.since or (now - datetime.timedelta(hours=24)).strftime(STAMP)
            until = now.strftime(STAMP)
            midnight = now.strftime("%Y-%m-%dT00:00:00Z")
            account = query(token, ACCOUNT_QUERY, {"account": os.environ["CLOUDFLARE_ACCOUNT_ID"], "script": args.script, "since": since, "midnight": midnight, "until": until})
            zone = query(token, ZONE_QUERY, {"zone": os.environ["CLOUDFLARE_ZONE_ID"], "host": args.host, "since": since, "until": until})
        stops = judge(account, zone)
    except (Unknown, OSError, KeyError, IndexError, TypeError, ValueError) as error:
        print(f"mcp-watch: UNKNOWN, {error}")
        return 3
    print(f"mcp-watch: {'STOP, ' + '; '.join(stops) if stops else 'within thresholds'}")
    return 2 if stops else 0


if __name__ == "__main__":
    sys.exit(main())
