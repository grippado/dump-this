import { afterEach, describe, expect, it, vi } from "vitest";
import worker, { type Env } from "../src/worker";

function send(env: Env, address = "203.0.113.7", body: BodyInit = "{}") {
  const headers = { "content-type": "application/json", accept: "application/json, text/event-stream", "cf-connecting-ip": address };
  return worker.fetch(new Request("http://local/mcp", { method: "POST", headers, body, duplex: "half" } as RequestInit), env);
}

function counting() {
  const keys: string[] = [];
  const env: Env = { LIMITER: { limit: async ({ key }) => (keys.push(key), { success: true }) } };
  return { keys, env };
}

describe("worker guards", () => {
  it("answers 503 without a rate limiter", async () => {
    expect((await send({})).status).toBe(503);
  });
  it("answers 503 when a source commit is required and missing or short", async () => {
    for (const SOURCE_COMMIT of [undefined, "", "abc1234"]) expect((await send({ ...counting().env, REQUIRE_SOURCE_COMMIT: "1", SOURCE_COMMIT })).status).toBe(503);
    expect((await send({ ...counting().env, REQUIRE_SOURCE_COMMIT: "1", SOURCE_COMMIT: "a".repeat(40) })).status).not.toBe(503);
  });
  it("counts one /64 as one client and keeps IPv4 whole", async () => {
    const { keys, env } = counting();
    for (const address of ["2001:db8:1:2::1", "2001:0db8:0001:0002:ffff:ffff:ffff:ffff", "2001:db8:1:3::1", "203.0.113.7"]) await send(env, address);
    expect(keys).toEqual(["2001:db8:1:2", "2001:db8:1:2", "2001:db8:1:3", "203.0.113.7"]);
  });
  it("answers 400 when the upload breaks", async () => {
    const broken = new ReadableStream({ pull: (c) => c.error(new Error("gone")) });
    expect((await send(counting().env, "203.0.113.7", broken)).status).toBe(400);
  });
});

describe("burst guard", () => {
  afterEach(() => vi.useRealTimers());

  it("refuses the 101st request of one client in ten seconds, before the binding, and recovers", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date("2030-01-01T00:00:00Z"));
    const { keys, env } = counting();
    const statuses = [];
    for (let i = 0; i < 101; i++) statuses.push((await send(env, "198.51.100.1")).status);
    expect(statuses.slice(0, 100)).not.toContain(429);
    expect(statuses[100]).toBe(429);
    expect(keys).toHaveLength(100);
    expect((await send(env, "198.51.100.2")).status).not.toBe(429);
    vi.setSystemTime(new Date("2030-01-01T00:00:09Z"));
    const refused = await send(env, "198.51.100.1");
    expect([refused.status, refused.headers.get("retry-after")]).toEqual([429, "10"]);
    vi.setSystemTime(new Date("2030-01-01T00:00:10Z"));
    expect((await send(env, "198.51.100.1")).status).not.toBe(429);
  });

  it("forgets the oldest client past 1000 and ignores a configured limit below the default", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(new Date("2031-01-01T00:00:00Z"));
    const env: Env = { ...counting().env, BURST_LIMIT: "5" };
    for (let i = 0; i < 100; i++) expect((await send(env, "192.0.2.1")).status).not.toBe(429);
    expect((await send(env, "192.0.2.1")).status).toBe(429);
    for (let i = 0; i < 1000; i++) await send(env, `10.1.${i >> 8}.${i & 255}`);
    expect((await send(env, "192.0.2.1")).status).not.toBe(429);
  });
});

describe("expiry", () => {
  const paths = ["/mcp", "/", "/.well-known/openai-apps-challenge"];
  const closed = ["", "2020-01-01T00:00:00Z", "tomorrow", "2999-01-01", "2999-13-45T99:99:99Z"];

  it("answers 410 on every path once closed, before the rate limit", async () => {
    const { keys, env } = counting();
    for (const EXPIRES_AT of closed) {
      for (const path of paths) {
        const response = await worker.fetch(new Request(`http://local${path}`), { ...env, EXPIRES_AT, OPENAI_CHALLENGE_TOKEN: "t" });
        expect([EXPIRES_AT, path, response.status]).toEqual([EXPIRES_AT, path, 410]);
      }
    }
    expect(keys).toEqual([]);
  });
  it("serves while the date is ahead and when there is no expiry", async () => {
    for (const extra of [{ EXPIRES_AT: "2999-01-01T00:00:00Z" }, {}]) {
      const { keys, env } = counting();
      expect((await send({ ...env, ...extra })).status).not.toBe(410);
      expect(keys).toHaveLength(1);
    }
  });
});
