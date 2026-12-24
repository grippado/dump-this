import { describe, expect, it } from "vitest";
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
