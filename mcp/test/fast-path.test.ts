import { createMcpHandler } from "@modelcontextprotocol/server";
import { describe, expect, it, vi } from "vitest";
import snapshot from "../../marketplace/snapshot/v1.json";
import { fastPath } from "../src/fast-path";
import listing from "../src/listing.json";
import * as server from "../src/server";
import worker from "../src/worker";

const COMMIT = "a".repeat(40);
const HEADERS = { "content-type": "application/json", accept: "application/json, text/event-stream" };

async function view(response: Response) {
  return { status: response.status, headers: Object.fromEntries(response.headers), body: await response.text() };
}

async function sdk(body: string, headers: Record<string, string>, commit = COMMIT) {
  const handler = createMcpHandler(() => server.createServer(snapshot as never, commit), {
    maxRequestBodySize: 16 * 1024,
    maxSubscriptions: 0,
    responseMode: "json",
    onerror: () => {},
    logger: { debug: () => {}, warn: () => {} },
  });
  return view(await handler.fetch(new Request("http://local/mcp", { method: "POST", headers, body })));
}

async function compare(message: unknown, headers: Record<string, string> = HEADERS, commit = COMMIT) {
  const body = typeof message === "string" ? message : JSON.stringify(message);
  const quick = fastPath(new Headers(headers), body, snapshot as never, commit);
  if (quick === null) return false;
  expect(await view(quick), body).toEqual(await sdk(body, headers, commit));
  return true;
}

const request = (method: string, params?: unknown, id: unknown = 1) => ({ jsonrpc: "2.0", id, method, ...(params === undefined ? {} : { params }) });
const call = (name: string, args?: unknown, extra: object = {}) => request("tools/call", { name, ...(args === undefined ? {} : { arguments: args }), ...extra });
const clientInfo = { name: "c", version: "1" };
const codexMeta = { progressToken: 0, callId: "c0", "x-codex-turn-metadata": { session_id: "s", nested: [1, { a: null }] } };
const pack = { id: "pack-ledger", version: "1.0.0", skillVersion: "1.6.1" };

const FAST: [string, unknown, Record<string, string>?][] = [
  ["initialize from Codex", request("initialize", { protocolVersion: "2025-06-18", capabilities: { elicitation: { form: {}, url: {} } }, clientInfo: { name: "codex-mcp-client", title: "Codex", version: "0.180.0" } }, 0)],
  [
    "initialize from Inspector",
    request("initialize", { protocolVersion: "2025-11-25", capabilities: { roots: { listChanged: true }, extensions: { "io.modelcontextprotocol/tasks": {} } }, clientInfo }),
  ],
  ["initialize with sampling", request("initialize", { protocolVersion: "2024-11-05", capabilities: { sampling: {} }, clientInfo, _meta: {} })],
  ["initialized", { jsonrpc: "2.0", method: "notifications/initialized" }, { ...HEADERS, "mcp-protocol-version": "2025-06-18" }],
  ["ping", request("ping", undefined, "abc")],
  ["tools/list", request("tools/list")],
  ["tools/list from Codex", request("tools/list", { _meta: { progressToken: 0 } }), { ...HEADERS, accept: "text/event-stream, application/json", "mcp-protocol-version": "2025-06-18" }],
  ["list", call("list_catalog", {})],
  ["list without arguments", call("list_catalog")],
  ["list page", call("list_catalog", { kind: "style", limit: 2 })],
  ["list from Codex", call("list_catalog", {}, { _meta: codexMeta })],
  ["search", call("search_catalog", { tags: ["announce"], keywords: ["ledger"], limit: 20 })],
  ["search with a hint", call("search_catalog", { kind: "style", tags: ["announce"] })],
  ["get", call("get_catalog_item", pack)],
  ["get latest", call("get_catalog_item", { id: "pack-signal" })],
  ["recommend", call("recommend_combinations", { recipe: "report", feelings: ["trust"], limit: 5 })],
  ["recommend by goal", call("recommend_combinations", { goals: ["decide"], style: "classic" })],
];

const meta = { "io.modelcontextprotocol/protocolVersion": "2026-07-28", "io.modelcontextprotocol/clientInfo": clientInfo, "io.modelcontextprotocol/clientCapabilities": {} };

const FALLBACK: [string, unknown, Record<string, string>?][] = [
  ["new protocol list", request("tools/list", { _meta: meta }), { ...HEADERS, "mcp-protocol-version": "2026-07-28", "mcp-method": "tools/list" }],
  ["new protocol envelope without headers", request("tools/list", { _meta: meta })],
  ["method header", request("tools/list"), { ...HEADERS, "mcp-method": "tools/list" }],
  ["name header", call("list_catalog", {}), { ...HEADERS, "mcp-name": "list_catalog" }],
  ["unknown protocol header", request("ping"), { ...HEADERS, "mcp-protocol-version": "1999-01-01" }],
  ["json only accept", request("ping"), { "content-type": "application/json", accept: "application/json" }],
  ["text content type", request("ping"), { ...HEADERS, "content-type": "text/plain" }],
  ["unknown initialize version", request("initialize", { protocolVersion: "2099-01-01", capabilities: {}, clientInfo })],
  ["initialize without client", request("initialize", { protocolVersion: "2025-11-25", capabilities: {} })],
  ["odd capability", request("initialize", { protocolVersion: "2025-11-25", capabilities: { roots: { listChanged: "yes" } }, clientInfo })],
  ["notification with params", { jsonrpc: "2.0", method: "notifications/initialized", params: [] }],
  ["other notification", { jsonrpc: "2.0", method: "notifications/cancelled" }],
  ["response", { jsonrpc: "2.0", id: 1, result: {} }],
  ["unknown method", request("resources/list")],
  ["discover", request("server/discover")],
  ["cursor on tools/list", request("tools/list", { cursor: "x" })],
  ["null id", request("ping", undefined, null)],
  ["float id", request("ping", undefined, 1.5)],
  ["unsafe id", '{"jsonrpc":"2.0","id":9007199254740993,"method":"ping"}'],
  ["no version", { id: 1, method: "ping" }],
  ["extra member", { ...request("ping"), extra: 1 }],
  ["array params", request("tools/list", [])],
  ["null params", request("tools/list", null)],
  ["bad json", "{"],
  ["scalar", "1"],
  ["unknown tool", call("nope", {})],
  ["inherited tool name", call("toString", {})],
  ["no tool name", request("tools/call", {})],
  ["extra argument", call("list_catalog", { x: 1 })],
  ["proto argument", '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_catalog","arguments":{"__proto__":{"a":1}}}}'],
  ["null arguments", call("list_catalog", null)],
  ["string limit", call("list_catalog", { limit: "2" })],
  ["zero limit", call("list_catalog", { limit: 0 })],
  ["bad id", call("get_catalog_item", { id: "x" })],
  ["unpublished version", call("get_catalog_item", { id: "pack-ledger", version: "99.0.0" })],
  ["old skill", call("get_catalog_item", { ...pack, skillVersion: "1.5.0" })],
  ["nothing to recommend", call("recommend_combinations", {})],
  ["bad cursor", call("list_catalog", { cursor: "zzz" })],
  ["reserved meta", call("list_catalog", {}, { _meta: { "io.modelcontextprotocol/related-task": { taskId: "1" } } })],
  ["bad progress token", call("list_catalog", {}, { _meta: { progressToken: {} } })],
  ["task augmented call", call("list_catalog", {}, { task: {} })],
];

const word = (length: number) => "a".repeat(length);
const item = { id: "pack-ledger" };
const report = { recipe: "report" };
const BOUNDS: [string, string, object, unknown, unknown][] = [
  ["list_catalog", "limit", {}, 20, 21],
  ["list_catalog", "limit", {}, 1, 0],
  ["search_catalog", "limit", {}, 20, 21],
  ["search_catalog", "keywords", {}, [word(2), word(24), word(3), word(4), word(5)], [word(2), word(3), word(4), word(5), word(6), word(7)]],
  ["search_catalog", "keywords", {}, [word(24)], [word(25)]],
  ["search_catalog", "keywords", {}, ["a-1"], ["A b"]],
  ["search_catalog", "tags", {}, Array(5).fill("announce"), Array(6).fill("announce")],
  ["search_catalog", "kind", {}, "pack", "packs"],
  ["get_catalog_item", "id", item, "pack-signal", "pack--signal"],
  ["get_catalog_item", "version", item, "1.0.0", "1.0.00"],
  ["get_catalog_item", "skillVersion", item, "1.6.1000000000000000", "1.6.99999999999999999"],
  ["recommend_combinations", "limit", report, 5, 6],
  ["recommend_combinations", "goals", {}, ["decide", "present", "persuade"], ["decide", "present", "persuade", "decide"]],
  ["recommend_combinations", "feelings", report, ["trust", "curiosity"], ["trust", "curiosity", "trust"]],
  ["recommend_combinations", "recipe", {}, "report", "reports"],
  ["recommend_combinations", "style", report, "classic", "plain"],
  ["recommend_combinations", "skillVersion", report, "1.6.1", "1.6"],
];

describe("fast path", () => {
  it.each(["\ud800", "\ufffd"])("leaves replaced characters to the SDK (%j)", async (odd) => {
    expect(await compare(request("ping", { _meta: { a: odd.repeat(10) } }).valueOf())).toBe(odd === "\ud800");
  });

  it("gives the SDK verdict to a body that grows past the limit when decoded", async () => {
    const bytes = Buffer.concat([Buffer.from('{"jsonrpc":"2.0","id":1,"method":"ping","params":{"_meta":{"a":"'), Buffer.alloc(6000, 0xff), Buffer.from('"}}}')]);
    const env = { LIMITER: { limit: async () => ({ success: true }) } } as never;
    const response = await worker.fetch(new Request("http://local/mcp", { method: "POST", headers: HEADERS, body: bytes }), env);
    expect(response.status).toBe(413);
  });

  it("is wired into the worker, which skips the SDK for a known shape", async () => {
    const spy = vi.spyOn(server, "createServer");
    const env = { LIMITER: { limit: async () => ({ success: true }) } } as never;
    const post = (body: unknown) => worker.fetch(new Request("http://local/mcp", { method: "POST", headers: HEADERS, body: JSON.stringify(body) }), env);
    expect((await post(request("tools/list"))).status).toBe(200);
    expect(spy).not.toHaveBeenCalled();
    expect((await post(request("resources/list"))).status).toBe(200);
    expect(spy).toHaveBeenCalled();
    spy.mockRestore();
  });

  it.each(FAST)("answers %s with the same bytes as the SDK", async (_, message, headers) => {
    expect(await compare(message, headers)).toBe(true);
  });

  it.each(FALLBACK)("leaves %s to the SDK", async (_, message, headers) => {
    expect(await compare(message, headers)).toBe(false);
  });

  it.each(BOUNDS)("agrees with the SDK at the limit of %s.%s", async (name, field, valid, atLimit, beyond) => {
    expect(await compare(call(name, { ...valid, [field]: atLimit }))).toBe(true);
    expect(await compare(call(name, { ...valid, [field]: beyond }))).toBe(false);
  });

  it.each(["list_catalog", "search_catalog"])("agrees with the SDK on the cursors of %s", async (name) => {
    const quick = fastPath(new Headers(HEADERS), JSON.stringify(call(name, { limit: 1 })), snapshot as never, COMMIT)!;
    const { nextCursor } = JSON.parse((await quick.text()).split("data: ")[1]).result.structuredContent;
    expect(nextCursor).toBeTruthy();
    expect(await compare(call(name, { limit: 1, cursor: nextCursor }))).toBe(true);
    expect(await compare(call(name, { cursor: "a".repeat(33) }))).toBe(false);
  });

  it("omits the deployment without a commit, like the SDK", async () => {
    for (const commit of ["", "nope"]) expect(await compare(call("list_catalog", {}), HEADERS, commit)).toBe(true);
  });

  it("serves all published items with the bytes of the SDK", async () => {
    for (const { id, version } of snapshot.items) expect(await compare(call("get_catalog_item", { id, version }))).toBe(true);
    expect(snapshot.items).toHaveLength(17);
  });

  it("keeps the generated listing equal to the SDK", async () => {
    const read = async (message: unknown) => JSON.parse((await sdk(JSON.stringify(message), HEADERS)).body.split("data: ")[1]).result;
    const tools = await read(request("tools/list"));
    const { protocolVersion, ...initialize } = await read(request("initialize", { protocolVersion: "2025-11-25", capabilities: {}, clientInfo }));
    expect(protocolVersion).toBe("2025-11-25");
    await expect(`${JSON.stringify({ initialize, tools }, null, 2)}\n`).toMatchFileSnapshot("../src/listing.json");
  });

  it("never disagrees with the SDK on generated requests", async () => {
    let seed = 7;
    const random = (n: number) => (seed = (seed * 48271) % 2147483647) % n;
    const pick = <T>(values: T[]) => values[random(values.length)];
    const scalars = [0, 1, 5, 20, 21, -1, 1.5, "", "report", "style", "pack", "classic", "trust", "decide", "announce", "ledger", "1.0.0", "1.6.1", "01.0.0", "pack-ledger", "style-classic", "a".repeat(70), true, null];
    const value = (depth: number): unknown => (depth > 1 || random(3) ? pick(scalars) : random(2) ? Array.from({ length: random(7) }, () => value(depth + 1)) : object(depth + 1));
    const keys = ["kind", "cursor", "limit", "keywords", "tags", "id", "version", "skillVersion", "recipe", "goals", "feelings", "style", "extra", "constructor", "progressToken", "roots", "listChanged", "name", "title"];
    const object = (depth: number) => Object.fromEntries(Array.from({ length: random(4) }, () => [pick(keys), value(depth)]));
    const names = ["list_catalog", "search_catalog", "get_catalog_item", "recommend_combinations", "nope"];
    const fields: Record<string, string[]> = {
      list_catalog: ["kind", "cursor", "limit"],
      search_catalog: ["keywords", "kind", "tags", "cursor", "limit"],
      get_catalog_item: ["id", "version", "skillVersion"],
      recommend_combinations: ["recipe", "goals", "feelings", "style", "skillVersion", "limit"],
      nope: ["x"],
    };
    const valid: Record<string, object[]> = {
      list_catalog: [{}, { kind: "style" }, { limit: 3 }],
      search_catalog: [{ tags: ["announce"] }, { keywords: ["ledger"] }, {}],
      get_catalog_item: [{ id: "pack-ledger" }, { id: "style-classic" }, { id: "pack-signal", version: "1.0.0" }],
      recommend_combinations: [{ recipe: "report" }, { goals: ["decide"] }],
    };
    const answered: Record<string, number> = {};
    for (let i = 0; i < 1500; i++) {
      const name = pick(names);
      const base = name in valid ? pick(valid[name]) : {};
      const args = random(4) ? { ...base, ...Object.fromEntries(fields[name].filter(() => !random(6)).map((key) => [key, value(0)])) } : object(0);
      const shaped = random(6)
        ? call(name, args, random(4) ? {} : { _meta: object(0) })
        : request(pick(["initialize", "ping", "tools/list"]), object(0), pick([1, "x", null, 2.5, 0]));
      if ((await compare(shaped)) && shaped.method === "tools/call") answered[name] = (answered[name] ?? 0) + 1;
    }
    for (const name of Object.keys(valid)) expect(answered[name] ?? 0, name).toBeGreaterThan(40);
  }, 120_000);
});
