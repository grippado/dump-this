import { FEELINGS, GOALS, KINDS, RECIPES, STYLES, TAGS, get, list, recommend, search, type Snapshot } from "./catalog";
import listing from "./listing.json";

type Check = (value: unknown) => boolean;
type Plain = Record<string, unknown>;
type Tool = { fields: Record<string, Check>; required?: string[]; run: (snapshot: Snapshot, input: never) => object };

const PROTOCOLS = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05", "2024-10-07"];
const MEDIA = ["application/json", "application/json; charset=utf-8"];
const RESERVED_META = "io.modelcontextprotocol/";
const COMMIT = /^[0-9a-f]{40}$/;
const SEMVER = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;

const plain = (value: unknown): value is Plain => typeof value === "object" && value !== null && !Array.isArray(value);
const shape = (value: unknown, fields: Record<string, Check>, required: string[] = []): value is Plain =>
  plain(value) && required.every((key) => Object.hasOwn(value, key)) && Object.keys(value).every((key) => Object.hasOwn(fields, key) && fields[key](value[key]));
const text: Check = (value) => typeof value === "string";
const flag: Check = (value) => typeof value === "boolean";
const empty: Check = (value) => shape(value, {});
const short = (max: number): Check => (value) => typeof value === "string" && value.length <= max;
const matching = (max: number, pattern: RegExp): Check => (value) => typeof value === "string" && value.length <= max && pattern.test(value);
const oneOf = (values: readonly string[]): Check => (value) => typeof value === "string" && values.includes(value);
const upTo = (max: number, check: Check): Check => (value) => Array.isArray(value) && value.length <= max && value.every(check);
const whole = (max: number): Check => (value) => Number.isInteger(value) && (value as number) >= 1 && (value as number) <= max;
const token: Check = (value) => typeof value === "string" || Number.isSafeInteger(value);

const meta: Check = (value) =>
  plain(value) && Object.entries(value).every(([key, entry]) => !key.startsWith(RESERVED_META) && key !== "__proto__" && (key !== "progressToken" || token(entry)));

const capabilities: Check = (value) =>
  shape(value, {
    roots: (roots) => shape(roots, { listChanged: flag }),
    sampling: empty,
    elicitation: (elicitation) => shape(elicitation, { form: empty, url: empty }),
    extensions: (extensions) => plain(extensions) && Object.keys(extensions).every((key) => key !== "__proto__" && empty(extensions[key])),
  });

const version = matching(20, SEMVER);
const cursor = short(32);

const TOOLS: Record<string, Tool> = {
  list_catalog: { fields: { kind: oneOf(KINDS), cursor, limit: whole(20) }, run: list },
  search_catalog: {
    fields: { keywords: upTo(5, matching(24, /^[a-z0-9-]{2,24}$/)), kind: oneOf(KINDS), tags: upTo(5, oneOf(TAGS)), cursor, limit: whole(20) },
    run: search,
  },
  get_catalog_item: {
    fields: { id: matching(63, /^(recipe|style|pack)-[a-z0-9]+(-[a-z0-9]+)*$/), version, skillVersion: version },
    required: ["id"],
    run: get,
  },
  recommend_combinations: {
    fields: { recipe: oneOf(RECIPES), goals: upTo(3, oneOf(GOALS)), feelings: upTo(2, oneOf(FEELINGS)), style: oneOf(STYLES), skillVersion: version, limit: whole(5) },
    run: recommend,
  },
};

const PARAMS: Record<string, { fields: Record<string, Check>; required?: string[] }> = {
  initialize: {
    fields: { protocolVersion: oneOf(PROTOCOLS), capabilities, clientInfo: (info) => shape(info, { name: text, title: text, version: text }, ["name", "version"]), _meta: meta },
    required: ["protocolVersion", "capabilities", "clientInfo"],
  },
  ping: { fields: { _meta: meta } },
  "tools/list": { fields: { _meta: meta } },
  "tools/call": { fields: { name: oneOf(Object.keys(TOOLS)), arguments: plain, _meta: meta }, required: ["name"] },
};

function accepts(headers: Headers) {
  const accept = (headers.get("accept") ?? "").split(",").map((part) => part.trim());
  const protocol = headers.get("mcp-protocol-version");
  return (
    MEDIA.includes(headers.get("content-type") ?? "") &&
    accept.includes("application/json") &&
    accept.includes("text/event-stream") &&
    (protocol === null || PROTOCOLS.includes(protocol)) &&
    !headers.has("mcp-method") &&
    !headers.has("mcp-name")
  );
}

function resultFor(method: string, params: Plain, snapshot: Snapshot, commit: string): object | null {
  if (method === "initialize") return { protocolVersion: params.protocolVersion, ...listing.initialize };
  if (method === "ping") return {};
  if (method === "tools/list") return listing.tools;
  const tool = TOOLS[params.name as string];
  const input = params.arguments ?? {};
  if (!shape(input, tool.fields, tool.required)) return null;
  try {
    const structuredContent = { ...tool.run(snapshot, input as never), ...(COMMIT.test(commit) ? { deployment: { commit } } : {}) };
    return { content: [{ type: "text", text: JSON.stringify(structuredContent) }], structuredContent };
  } catch {
    return null;
  }
}

export function fastPath(headers: Headers, body: string, snapshot: Snapshot, commit = ""): Response | null {
  if (!accepts(headers) || body.includes("\ufffd")) return null;
  let message: unknown;
  try {
    message = JSON.parse(body);
  } catch {
    return null;
  }
  if (!plain(message) || message.jsonrpc !== "2.0") return null;
  if (message.method === "notifications/initialized") {
    return shape(message, { jsonrpc: text, method: text }) ? new Response(null, { status: 202 }) : null;
  }
  if (!shape(message, { jsonrpc: text, id: token, method: oneOf(Object.keys(PARAMS)), params: plain }, ["id", "method"])) return null;
  const method = message.method as string;
  const params = message.params ?? {};
  if (!shape(params, PARAMS[method].fields, PARAMS[method].required)) return null;
  const result = resultFor(method, params, snapshot, commit);
  if (result === null) return null;
  return new Response(`event: message\ndata: ${JSON.stringify({ result, jsonrpc: "2.0", id: message.id })}\n\n`, {
    headers: { "cache-control": "no-cache, no-transform", connection: "keep-alive", "content-type": "text/event-stream", "x-accel-buffering": "no" },
  });
}
