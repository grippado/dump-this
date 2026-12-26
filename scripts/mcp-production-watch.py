#!/usr/bin/env python3
import argparse
import datetime
import http.client
import json
import os
import sys
import urllib.request
from pathlib import Path

API = "https://api.cloudflare.com/client/v4/graphql"
CPU_P99_MICROSECONDS = 10_000
ACCOUNT_REQUESTS_PER_DAY = 50_000
PAID_CPU_P99_MICROSECONDS = 50_000
PAID_REQUESTS_PER_DAY = 300_000
PAID_REQUESTS_PER_CYCLE = 8_000_000
PAID_CPU_MS_PER_CYCLE = 24_000_000
PAID_PERIOD_DAYS = 31
ROW_LIMIT = 1_000
EDGE_TOLERANCE = 0.2
EDGE_SLACK = 5
SAMPLED_MARGIN = 0.8
STAMP = "%Y-%m-%dT%H:%M:%SZ"

ACCOUNT_QUERY = """query($account: String!, $script: String!, $since: Time!, $midnight: Time!, $until: Time!) {
  viewer { accounts(filter: {accountTag: $account}) {
    worker: workersInvocationsAdaptive(limit: 1000, filter: {scriptName: $script, datetime_geq: $since, datetime_leq: $until}) {
      dimensions { status } avg { sampleInterval } sum { requests errors } quantiles { cpuTimeP50 cpuTimeP99 }
    }
    account: workersInvocationsAdaptive(limit: 1000, filter: {datetime_geq: $midnight, datetime_leq: $until}) {
      dimensions { date scriptName } avg { sampleInterval } sum { requests }
    }
    pages: pagesFunctionsInvocationsAdaptiveGroups(limit: 1000, filter: {datetime_geq: $midnight, datetime_leq: $until}) {
      dimensions { date scriptName } avg { sampleInterval } sum { requests }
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


CYCLE_QUERY = """query($account: String!, $start: Time!, $until: Time!) {
  viewer { accounts(filter: {accountTag: $account}) {
    settings {
      workersInvocationsAdaptive { enabled maxDuration maxPageSize notOlderThan }
      pagesFunctionsInvocationsAdaptiveGroups { enabled maxDuration maxPageSize notOlderThan }
    }
    cycle: workersInvocationsAdaptive(limit: 1000, filter: {datetime_geq: $start, datetime_leq: $until}) {
      dimensions { date scriptName } avg { sampleInterval } sum { requests cpuTimeUs }
    }
    cyclePages: pagesFunctionsInvocationsAdaptiveGroups(limit: 1000, filter: {datetime_geq: $start, datetime_leq: $until}) {
      dimensions { scriptName } avg { sampleInterval } sum { requests }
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


def window(since, now):
    since = since or (now - datetime.timedelta(hours=24)).strftime(STAMP)
    midnight = datetime.datetime.strptime(since, STAMP).strftime("%Y-%m-%dT00:00:00Z")
    return since, midnight, now.strftime(STAMP)


def rows(answer, group, name):
    if answer.get("errors"):
        raise Unknown(f"the analytics API answered errors: {answer['errors'][0].get('message', '?')}")
    return answer["data"]["viewer"][group][0][name]


def unqueryable(settings):
    needed = PAID_PERIOD_DAYS * 86_400
    for name in ("workersInvocationsAdaptive", "pagesFunctionsInvocationsAdaptiveGroups"):
        limits = settings[name]
        if limits["enabled"] is not True or limits["maxDuration"] < needed or limits["notOlderThan"] < needed or limits["maxPageSize"] < ROW_LIMIT:
            yield name


def judge_period(answer, seen, script, invocations, stops, unsure):
    try:
        workers = rows(answer, "accounts", "cycle")
        pages = rows(answer, "accounts", "cyclePages")
        requests = sum(r["sum"]["requests"] for r in workers + pages)
        own = sum(r["sum"]["requests"] for r in workers if r["dimensions"]["scriptName"] == script)
        cpu = sum(r["sum"]["cpuTimeUs"] for r in workers) / 1000
        sampled = any(r["avg"]["sampleInterval"] > 1 for r in workers + pages)
    except (Unknown, KeyError, IndexError, TypeError) as error:
        unsure.append(f"the {PAID_PERIOD_DAYS} day totals could not be read: {error}")
        return
    print(f"rows of the last {PAID_PERIOD_DAYS} days: {requests} requests (stop above {PAID_REQUESTS_PER_CYCLE}), {cpu:.0f} CPU ms of Workers (stop above {PAID_CPU_MS_PER_CYCLE})")
    try:
        short = list(unqueryable(rows(answer, "accounts", "settings")))
        dates = sorted(r["dimensions"]["date"] for r in workers)
    except (Unknown, KeyError, IndexError, TypeError) as error:
        unsure.append(f"the query window of the {PAID_PERIOD_DAYS} days could not be read: {error}")
    else:
        if short:
            unsure.append(f"the API does not serve {PAID_PERIOD_DAYS} days of {', '.join(short)}")
        print(f"first day with rows in the {PAID_PERIOD_DAYS} day query: {dates[0] if dates else 'none'}; a day without rows does not prove there was no traffic")
    if requests > PAID_REQUESTS_PER_CYCLE:
        stops.append("billing period requests above the limit")
    if cpu > PAID_CPU_MS_PER_CYCLE:
        stops.append("billing period CPU above the limit")
    if len(workers) >= ROW_LIMIT or len(pages) >= ROW_LIMIT:
        unsure.append("a period answer reached the row limit")
    if requests < 0.9 * seen or own < 0.9 * invocations:
        unsure.append("the period totals do not cover the window that was read")
    if pages:
        unsure.append("Pages Functions ran in the period and their CPU is not in the total")
    if sampled and (requests > SAMPLED_MARGIN * PAID_REQUESTS_PER_CYCLE or cpu > SAMPLED_MARGIN * PAID_CPU_MS_PER_CYCLE):
        unsure.append("the period totals are sampled estimates close to the limit")


def judge(account, zone, script, plan="free", cycle=None):
    paid = plan == "paid"
    cpu_limit = PAID_CPU_P99_MICROSECONDS if paid else CPU_P99_MICROSECONDS
    daily_limit = PAID_REQUESTS_PER_DAY if paid else ACCOUNT_REQUESTS_PER_DAY
    worker = rows(account, "accounts", "worker")
    workers = rows(account, "accounts", "account")
    pages = rows(account, "accounts", "pages")
    unsure = []
    try:
        edge = rows(zone, "zones", "edge")
    except (Unknown, KeyError, IndexError, TypeError) as error:
        edge = None
        unsure.append(f"the edge answers could not be read: {error}")

    invocations = sum(r["sum"]["requests"] for r in worker)
    exceeded = sum(r["sum"]["requests"] for r in worker if r["dimensions"]["status"] == "exceededResources")
    broken = sum(r["sum"]["requests"] for r in worker if r["dimensions"]["status"] not in ("success", "clientDisconnected", "exceededResources"))
    errors = sum(r["sum"]["errors"] for r in worker)
    p99 = max((r["quantiles"]["cpuTimeP99"] for r in worker), default=0)
    days = {}
    for r in workers + pages:
        days[r["dimensions"]["date"]] = days.get(r["dimensions"]["date"], 0) + r["sum"]["requests"]
    busiest = max(days.values(), default=0)
    interval = max((r["avg"]["sampleInterval"] for r in worker + workers + pages), default=1)

    print(f"invocations of the Worker: {invocations}, errors: {errors}, ended in a failure: {broken}")
    print(f"exceeded resources (includes error 1102): {exceeded}")
    print(f"CPU P99: {p99 / 1000:.1f} ms (limit {cpu_limit / 1000:.0f} ms, {plan} plan)")
    print(f"account Worker and Pages Function requests on the busiest UTC day of the window: {busiest} (limit {daily_limit})")
    print(f"largest sample interval: {interval:.1f}; above 1 the counts are estimates, and none of them is a hard cap")

    stops = []
    if broken or errors:
        stops.append("the Worker is failing")
    if exceeded:
        stops.append("exceeded resources")
    if p99 > cpu_limit:
        stops.append("CPU P99 above the limit" + (" (fewer than 100 invocations, so P99 is close to the maximum)" if invocations < 100 else ""))
    if busiest > daily_limit:
        stops.append("account requests above the limit")

    checks = []
    if edge is not None:
        statuses = {r["dimensions"]["edgeResponseStatus"]: r["count"] for r in edge}
        print(f"edge answers by status: {dict(sorted(statuses.items()))}")
        limited = statuses.get(429, 0)
        server_errors = sum(count for status, count in statuses.items() if status >= 500)
        if limited:
            checks.append(f"{limited} answers were 429; stop if a legitimate client is confirmed among them")
        if server_errors:
            checks.append(f"{server_errors} answers were 5xx; find out what they were")
        if checks:
            checks.append("error 1027 cannot be told apart here")
        answered = sum(statuses.values())
        if not edge:
            unsure.append("no edge answer for the host in the window")
        elif abs(answered - invocations) > max(EDGE_SLACK, EDGE_TOLERANCE * invocations):
            unsure.append(f"{answered} edge answers against {invocations} invocations")
    for line in checks:
        print(f"check by hand: {line}")

    if any(len(group) >= ROW_LIMIT for group in (worker, workers, pages, edge or [])):
        unsure.append("an answer reached the row limit, so it may be cut off")
    if invocations == 0:
        unsure.append("no invocation of the Worker in the window, nothing to judge")
    elif sum(r["sum"]["requests"] for r in workers if r["dimensions"]["scriptName"] == script) < 0.9 * invocations:
        unsure.append("the account totals do not cover the invocations of the Worker")
    if any(r["avg"]["sampleInterval"] > 1 for r in worker):
        unsure.append("the invocations of the Worker are sampled, so no failure seen does not prove none happened")
    if interval > 1 and busiest > SAMPLED_MARGIN * daily_limit:
        unsure.append("the daily total is a sampled estimate close to the limit")
    if paid:
        judge_period(cycle or {}, sum(days.values()), script, invocations, stops, unsure)
    if unsure and not stops:
        raise Unknown("; ".join(unsure))
    return stops, checks


def optional(ask, token, text, variables):
    try:
        return ask(token, text, variables)
    except (OSError, http.client.HTTPException, ValueError) as error:
        return {"errors": [{"message": f"{type(error).__name__}: {error}"}]}


def fetch(ask, token, account_variables, zone_variables):
    account = ask(token, ACCOUNT_QUERY, account_variables)
    return account, optional(ask, token, ZONE_QUERY, zone_variables)


def main():
    parser = argparse.ArgumentParser(description="Read Cloudflare aggregates and apply the stop thresholds. Read-only.")
    parser.add_argument("--since", help="start of the window, as 2030-01-01T00:00:00Z; default 24 hours ago")
    parser.add_argument("--script", default="dump-this-mcp")
    parser.add_argument("--host", default="dump-this-mcp.gripp.link")
    parser.add_argument("--plan", choices=("free", "paid"), default="free")
    parser.add_argument("--fixture", help="read the two API answers from a JSON file instead of calling the API")
    args = parser.parse_args()
    try:
        if args.fixture:
            saved = json.loads(Path(args.fixture).read_text(encoding="utf-8"))
            account, zone, cycle = saved["account"], saved["zone"], saved.get("cycle")
        else:
            missing = [n for n in ("CLOUDFLARE_API_TOKEN", "CLOUDFLARE_ACCOUNT_ID", "CLOUDFLARE_ZONE_ID") if not os.environ.get(n)]
            if missing:
                raise Unknown(f"set {', '.join(missing)}")
            token = os.environ["CLOUDFLARE_API_TOKEN"]
            now = datetime.datetime.now(datetime.timezone.utc)
            since, midnight, until = window(args.since, now)
            start = (now - datetime.timedelta(days=PAID_PERIOD_DAYS)).strftime(STAMP)
            account, zone = fetch(
                query,
                token,
                {"account": os.environ["CLOUDFLARE_ACCOUNT_ID"], "script": args.script, "since": since, "midnight": midnight, "until": until},
                {"zone": os.environ["CLOUDFLARE_ZONE_ID"], "host": args.host, "since": since, "until": until},
            )
            cycle = optional(query, token, CYCLE_QUERY, {"account": os.environ["CLOUDFLARE_ACCOUNT_ID"], "start": start, "until": until}) if args.plan == "paid" else None
        stops, checks = judge(account, zone, args.script, args.plan, cycle)
    except (Unknown, OSError, http.client.HTTPException, KeyError, IndexError, TypeError, ValueError) as error:
        print(f"mcp-watch: UNKNOWN, {error}")
        return 3
    if stops:
        print(f"mcp-watch: STOP, {'; '.join(stops)}")
        return 2
    if checks:
        print("mcp-watch: CHECK BY HAND, no threshold tripped but this is not a pass")
        return 4
    print("mcp-watch: within thresholds")
    return 0


if __name__ == "__main__":
    sys.exit(main())
