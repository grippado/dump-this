import { createMcpHandler } from "@modelcontextprotocol/server";
import snapshot from "../../marketplace/snapshot/v1.json";
import { createServer } from "./server";

export interface Env {
  ALLOWED_ORIGINS?: string;
  SOURCE_COMMIT?: string;
  OPENAI_CHALLENGE_TOKEN?: string;
  LIMITER?: { limit(options: { key: string }): Promise<{ success: boolean }> };
}

const MAX_BODY_BYTES = 16 * 1024;

const quiet = () => {};

function plain(status: number, body: string, headers: Record<string, string> = {}) {
  return new Response(body, { status, headers: { "content-type": "text/plain; charset=utf-8", "x-content-type-options": "nosniff", ...headers } });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const { pathname } = new URL(request.url);
    if (pathname === "/.well-known/openai-apps-challenge") {
      if (request.method !== "GET" || !env.OPENAI_CHALLENGE_TOKEN) return plain(404, "not found");
      return plain(200, env.OPENAI_CHALLENGE_TOKEN);
    }
    if (pathname !== "/mcp") return plain(404, "not found");
    const origin = request.headers.get("origin");
    if (origin !== null && !(env.ALLOWED_ORIGINS ?? "").split(",").filter(Boolean).includes(origin)) return plain(403, "origin not allowed");
    if (env.LIMITER) {
      const { success } = await env.LIMITER.limit({ key: request.headers.get("cf-connecting-ip") ?? "unknown" });
      if (!success) return plain(429, "too many requests", { "retry-after": "60" });
    }
    const handler = createMcpHandler(() => createServer(snapshot, env.SOURCE_COMMIT), {
      maxRequestBodySize: MAX_BODY_BYTES,
      responseMode: "json",
      onerror: quiet,
      logger: { debug: quiet, warn: quiet },
    });
    return handler.fetch(request);
  },
};
