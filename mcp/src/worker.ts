import { createMcpHandler } from "@modelcontextprotocol/server";
import snapshot from "../../marketplace/snapshot/v1.json";
import { fastPath } from "./fast-path";
import { createServer } from "./server";

export interface Env {
  ALLOWED_ORIGINS?: string;
  SOURCE_COMMIT?: string;
  EXPIRES_AT?: string;
  REQUIRE_SOURCE_COMMIT?: string;
  BURST_LIMIT?: string;
  OPENAI_CHALLENGE_TOKEN?: string;
  LIMITER?: { limit(options: { key: string }): Promise<{ success: boolean }> };
}

const MAX_BODY_BYTES = 16 * 1024;
const DEFAULT_BURST_LIMIT = 100;
const BURST_WINDOW_MS = 10_000;
const BURST_KEYS = 1_000;

const bursts = new Map<string, { since: number; count: number }>();

function bursting(key: string, configured: string | undefined) {
  const limit = Math.max(DEFAULT_BURST_LIMIT, Number(configured) || 0);
  const now = Date.now();
  const current = bursts.get(key);
  if (current && now - current.since < BURST_WINDOW_MS) return ++current.count > limit;
  bursts.delete(key);
  if (bursts.size >= BURST_KEYS) bursts.delete(bursts.keys().next().value!);
  bursts.set(key, { since: now, count: 1 });
  return false;
}

const CORS_HEADERS = "content-type, accept, mcp-protocol-version, mcp-method, mcp-name";

const quiet = () => {};

const COMMIT_SHA = /^[0-9a-f]{40}$/;

const UTC_INSTANT = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;

function expired(until: string) {
  return !UTC_INSTANT.test(until) || !(Date.now() < Date.parse(until));
}

function plain(status: number, body: string, headers: Record<string, string> = {}) {
  return new Response(body, { status, headers: { "content-type": "text/plain; charset=utf-8", "x-content-type-options": "nosniff", ...headers } });
}

function clientKey(address: string) {
  if (!address.includes(":")) return address;
  const [head, tail] = address.split("::");
  const left = head.split(":").filter(Boolean);
  const right = (tail ?? "").split(":").filter(Boolean);
  const groups = tail === undefined ? left : [...left, ...Array(Math.max(0, 8 - left.length - right.length)).fill("0"), ...right];
  return groups.slice(0, 4).map((g) => parseInt(g, 16).toString(16)).join(":");
}

async function readBody(request: Request): Promise<string | null> {
  const reader = request.body?.getReader();
  if (!reader) return "";
  const decoder = new TextDecoder();
  let size = 0;
  let text = "";
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return text + decoder.decode();
    size += value.byteLength;
    if (size > MAX_BODY_BYTES) {
      await reader.cancel();
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
}

async function serve(request: Request, env: Env): Promise<Response> {
  if (request.method === "POST") {
    let body: string | null;
    try {
      body = await readBody(request);
    } catch {
      return plain(400, "request body could not be read");
    }
    if (body === null) return plain(413, "request body too large");
    if (body.trimStart().startsWith("[")) return plain(400, "batch requests are not supported");
    const quick = fastPath(request.headers, body, snapshot, env.SOURCE_COMMIT);
    if (quick) return quick;
    request = new Request(request.url, { method: "POST", headers: request.headers, body });
  }
  const handler = createMcpHandler(() => createServer(snapshot, env.SOURCE_COMMIT), {
    maxRequestBodySize: MAX_BODY_BYTES,
    maxSubscriptions: 0,
    responseMode: "json",
    onerror: quiet,
    logger: { debug: quiet, warn: quiet },
  });
  return handler.fetch(request);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (env.EXPIRES_AT !== undefined && expired(env.EXPIRES_AT)) return plain(410, "gone");
    const { pathname } = new URL(request.url);
    if (pathname === "/.well-known/openai-apps-challenge") {
      if (request.method !== "GET" || !env.OPENAI_CHALLENGE_TOKEN) return plain(404, "not found");
      return plain(200, env.OPENAI_CHALLENGE_TOKEN);
    }
    if (pathname !== "/mcp") return plain(404, "not found");
    const origin = request.headers.get("origin");
    if (origin !== null && !(env.ALLOWED_ORIGINS ?? "").split(",").filter(Boolean).includes(origin)) return plain(403, "origin not allowed");
    if (!env.LIMITER) return plain(503, "rate limiter is not configured");
    if (env.REQUIRE_SOURCE_COMMIT && !COMMIT_SHA.test(env.SOURCE_COMMIT ?? "")) return plain(503, "source commit is not set");
    const cors: Record<string, string> = origin === null ? {} : { "access-control-allow-origin": origin, vary: "origin" };
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: { ...cors, "access-control-allow-methods": "POST", "access-control-allow-headers": CORS_HEADERS } });
    }
    const key = clientKey(request.headers.get("cf-connecting-ip") ?? "unknown");
    if (bursting(key, env.BURST_LIMIT)) return plain(429, "too many requests", { ...cors, "retry-after": "10" });
    const { success } = await env.LIMITER.limit({ key });
    if (!success) return plain(429, "too many requests", { ...cors, "retry-after": "60" });
    const response = await serve(request, env);
    if (origin === null) return response;
    const headers = new Headers(response.headers);
    for (const [name, value] of Object.entries(cors)) headers.set(name, value);
    return new Response(response.body, { status: response.status, headers });
  },
};
