import { createHash } from "node:crypto";
import { describe, expect, it } from "vitest";
import snapshot from "../../marketplace/snapshot/v1.json";
import { CatalogError, get, latest, list, recommend, search, type Snapshot } from "../src/catalog";

const base: Snapshot = snapshot;
const report = base.items.find((e) => e.id === "recipe-report")!;
const withNewer: Snapshot = {
  ...base,
  items: [...base.items, { ...report, version: "1.1.0", compatibility: { ...report.compatibility, skillMin: "1.7.0" }, itemSha256: "0".repeat(64) }],
};
const empty: Snapshot = { schemaVersion: 1, snapshotId: "f".repeat(64), items: [] };

describe("versions", () => {
  it("lists only the latest version and keeps the older one fetchable", () => {
    expect(list(withNewer, { kind: "recipe" }).items.find((e) => e.id === "recipe-report")!.version).toBe("1.1.0");
    expect(get(withNewer, { id: "recipe-report", version: "1.0.0" }).item.itemSha256).toBe(report.itemSha256);
    expect(get(withNewer, { id: "recipe-report" }).availableVersions).toEqual(["1.1.0", "1.0.0"]);
  });
  it("picks the newest compatible version and refuses an incompatible one", () => {
    expect(get(withNewer, { id: "recipe-report", skillVersion: "1.6.1" }).item.version).toBe("1.0.0");
    expect(() => get(withNewer, { id: "recipe-report", version: "1.1.0", skillVersion: "1.6.1" })).toThrow("needs a skill from 1.7.0");
    expect(() => get(base, { id: "recipe-report", skillVersion: "2.0.0" })).toThrow(CatalogError);
  });
  it("recommends the older version when the newest does not fit the skill", () => {
    expect(recommend(withNewer, { recipe: "report", skillVersion: "1.6.1" }).combinations[0].recipe.version).toBe("1.0.0");
    expect(recommend(withNewer, { recipe: "report", skillVersion: "1.7.0" }).combinations[0].recipe.version).toBe("1.1.0");
  });
  it("names the published versions when one is missing", () => {
    expect(() => get(base, { id: "recipe-report", version: "9.9.9" })).toThrow("Available: 1.0.0");
    expect(() => get(base, { id: "recipe-nope" })).toThrow("No item has this id");
  });
});

describe("files", () => {
  it("returns checksums a client can verify", () => {
    for (const entry of latest(base)) {
      for (const file of entry.files) expect(createHash("sha256").update(file.text, "utf8").digest("hex")).toBe(file.sha256);
    }
  });
});

describe("list and search", () => {
  it("points to the other kinds when a kind filter empties a search", () => {
    const empty = search(base, { kind: "style", tags: ["announce"] });
    expect(empty.total).toBe(0);
    expect(empty).toHaveProperty("hint", expect.stringContaining("pack-signal"));
    expect(search(base, { tags: ["announce"] }).items.map((e) => e.id)).toContain("pack-signal");
  });
  it("adds no hint to a result with items or to a search nothing matches", () => {
    expect(search(base, { kind: "pack", tags: ["announce"] })).not.toHaveProperty("hint");
    expect(search(base, { kind: "style", keywords: ["zzzz"] })).not.toHaveProperty("hint");
    expect(search(base, { keywords: ["zzzz"] })).not.toHaveProperty("hint");
  });
  it("paginates every item once and never returns file text", () => {
    const seen: string[] = [];
    let cursor: string | undefined;
    do {
      const page = list(base, { limit: 5, cursor });
      seen.push(...page.items.map((e) => e.id));
      expect(page.items.every((e) => !("files" in e))).toBe(true);
      cursor = page.nextCursor;
    } while (cursor);
    expect(seen).toEqual(latest(base).map((e) => e.id));
  });
  it("refuses a cursor from another query", () => {
    const { nextCursor } = list(base, { limit: 5 });
    expect(() => search(base, { kind: "pack", cursor: nextCursor })).toThrow("not valid");
  });
  it("offers a pack for byos even without a feeling", () => {
    const [first] = recommend(base, { recipe: "report", style: "byos" }).combinations;
    expect(first.pack?.id).toBeDefined();
    expect(first.reasons).toContain("pack supports report");
    expect(recommend(base, { recipe: "story", style: "byos" }).combinations[0].reasons).toContain("no catalog pack supports story");
  });
  it("refuses a cursor from another snapshot", () => {
    expect(() => list(base, { cursor: "000000000000.5" })).toThrow("not valid");
  });
  it("answers empty catalogs and searches with no match", () => {
    expect(list(empty, {})).toMatchObject({ total: 0, items: [] });
    expect(search(base, { keywords: ["zzzz"] })).toMatchObject({ total: 0, items: [] });
    expect(recommend(empty, { recipe: "report" }).combinations).toEqual([]);
  });
  it("requires every filter to match", () => {
    expect(search(base, { kind: "pack", tags: ["trust"] }).items.map((e) => e.id)).toEqual(["pack-field-notes", "pack-ledger"]);
    expect(search(base, { keywords: ["release"], kind: "pack" }).items.map((e) => e.id)).toEqual(["pack-signal"]);
  });
});

describe("recommend", () => {
  it("needs a recipe or a goal", () => {
    expect(() => recommend(base, { feelings: ["calm"] })).toThrow("recipe or at least one goal");
  });
  it("never replaces an explicit style", () => {
    const out = recommend(base, { recipe: "report", style: "classic", feelings: ["drama"], limit: 5 });
    expect(out.combinations.map((c) => c.style.id)).toEqual(["style-classic"]);
    expect(out.combinations[0].pack).toBeUndefined();
    expect(out.combinations[0].reasons.join(" ")).toContain("only when the user asks for an overlay");
  });
  it("matches feelings and a supporting pack, deterministically", () => {
    const wish = { goals: ["decide"], feelings: ["trust"] };
    const out = recommend(base, wish);
    expect(out).toEqual(recommend(base, wish));
    expect(out.combinations).toHaveLength(3);
    expect(out.combinations[0].pack?.id).toBe("pack-ledger");
  });
  it("defaults to bold when nothing about style is said", () => {
    expect(recommend(base, { recipe: "slides" }).combinations.map((c) => c.style.id)).toEqual(["style-bold"]);
  });
});
