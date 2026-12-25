import { createHash } from "node:crypto";
import { Client, StreamableHTTPClientTransport } from "@modelcontextprotocol/client";
import { describe, expect, it } from "vitest";
import snapshot from "../../marketplace/snapshot/v1.json";
import { RECIPES } from "../src/catalog";
import worker, { type Env } from "../src/worker";

const COMMIT = "0123456789abcdef0123456789abcdef01234567";

type Item = Record<string, unknown> & { id: string; version: string; itemSha256: string };
const published = snapshot.items as unknown as Item[];

function canonical(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonical).join(",")}]`;
  if (value !== null && typeof value === "object") {
    const object = value as Record<string, unknown>;
    return `{${Object.keys(object).sort().map((k) => `${JSON.stringify(k)}:${canonical(object[k])}`).join(",")}}`;
  }
  return JSON.stringify(value);
}

function sha256(value: unknown) {
  return createHash("sha256").update(canonical(value), "utf8").digest("hex");
}

function digest({ itemSha256: _, ...rest }: Item) {
  return sha256(rest);
}

function stored(id: string, version: string): Item {
  return published.find((e) => e.id === id && e.version === version)!;
}

function withoutFiles({ files: _, ...rest }: Item) {
  return rest;
}

async function connect(mode: "legacy" | { pin: string }, commit: string | undefined) {
  const env: Env = { SOURCE_COMMIT: commit, BURST_LIMIT: "10000", LIMITER: { limit: async () => ({ success: true }) } };
  const client = new Client({ name: "integrity", version: "1.0.0" }, { versionNegotiation: { mode } });
  await client.connect(
    new StreamableHTTPClientTransport(new URL("http://local/mcp"), {
      fetch: (url, init) => worker.fetch(new Request(url, init), env),
    }),
  );
  await client.listTools();
  return client;
}

async function call(client: Client, name: string, args: Record<string, unknown>) {
  const result = (await client.callTool({ name, arguments: args })) as { isError?: boolean; content: { text: string }[]; structuredContent: any };
  expect(result.isError).toBeFalsy();
  expect(JSON.parse(result.content[0].text)).toEqual(result.structuredContent);
  return result.structuredContent;
}

describe.each([
  ["2026-07-28", { pin: "2026-07-28" }],
  ["legacy", "legacy"],
] as const)("served items keep their published digest (%s)", (_name, mode) => {
  it("serves the snapshot id of the stored items from every tool", async () => {
    expect(sha256([snapshot.items, snapshot.withdrawn])).toBe(snapshot.snapshotId);
    const client = await connect(mode, COMMIT);
    const { id, version } = published[0];
    for (const [name, args] of [
      ["list_catalog", {}],
      ["search_catalog", { tags: ["report"] }],
      ["get_catalog_item", { id, version }],
      ["recommend_combinations", { recipe: "report" }],
    ] as const) {
      expect((await call(client, name, args)).snapshotId).toBe(snapshot.snapshotId);
    }
    await client.close();
  });

  it("returns every item and version exactly as stored", async () => {
    const client = await connect(mode, COMMIT);
    for (const entry of published) {
      const { item, deployment } = await call(client, "get_catalog_item", { id: entry.id, version: entry.version });
      expect(item).toEqual(entry);
      expect(digest(item)).toBe(entry.itemSha256);
      expect(deployment).toEqual({ commit: COMMIT });
    }
    await client.close();
  });

  it("returns list and search summaries as stored", async () => {
    const client = await connect(mode, COMMIT);
    for (const [name, args] of [["list_catalog", {}], ["search_catalog", { tags: ["report"] }]] as const) {
      const page = await call(client, name, args);
      expect(page.items.length).toBeGreaterThan(0);
      for (const item of page.items) expect(item).toEqual(withoutFiles(stored(item.id, item.version)));
      expect(page.deployment).toEqual({ commit: COMMIT });
    }
    await client.close();
  });

  it("recommends references with the stored digests", async () => {
    const client = await connect(mode, COMMIT);
    for (const recipe of RECIPES) {
      const result = await call(client, "recommend_combinations", { recipe, style: "byos" });
      expect(result.combinations.length).toBeGreaterThan(0);
      for (const combination of result.combinations) {
        for (const ref of [combination.recipe, combination.style, combination.pack].filter(Boolean)) {
          expect(ref.itemSha256).toBe(stored(ref.id, ref.version).itemSha256);
        }
      }
      expect(result.deployment).toEqual({ commit: COMMIT });
    }
    await client.close();
  });

  it("omits the deployment when the commit is missing or malformed", async () => {
    for (const commit of [undefined, "", "main", COMMIT.slice(1), `${COMMIT}0`, COMMIT.toUpperCase()]) {
      const client = await connect(mode, commit);
      const page = await call(client, "list_catalog", {});
      expect(page).not.toHaveProperty("deployment");
      for (const item of page.items) expect(item).toEqual(withoutFiles(stored(item.id, item.version)));
      await client.close();
    }
  });
});
