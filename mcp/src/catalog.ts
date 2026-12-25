export const KINDS = ["recipe", "style", "pack"] as const;
export const RECIPES = ["changelog", "comparison", "dashboard", "doc", "landing", "report", "slides", "story"] as const;
export const STYLES = ["avant-garde", "bold", "byos", "classic", "mixxed-feel", "refined"] as const;
export const GOALS = ["announce", "decide", "explain", "monitor", "persuade", "present", "report", "teach"] as const;
export const FEELINGS = ["calm", "curiosity", "drama", "joy", "trust", "urgency"] as const;
export const TAGS = [...new Set([...GOALS, ...FEELINGS, ...RECIPES])] as [string, ...string[]];

export type Kind = (typeof KINDS)[number];

export interface Entry {
  id: string;
  kind: string;
  version: string;
  title: string;
  summary: string;
  author: string;
  license: string;
  compatibility: { skillMin: string; skillBelow: string; contracts: string[] };
  goals: string[];
  feelings: string[];
  formats: string[];
  files: { path: string; mediaType: string; sha256: string; text: string }[];
  provenance: { repository: string; curation: string };
  itemSha256: string;
}

export interface Snapshot {
  schemaVersion: number;
  snapshotId: string;
  items: Entry[];
}

export class CatalogError extends Error {}

export function compareVersions(a: string, b: string): number {
  const left = a.split(".").map(Number);
  const right = b.split(".").map(Number);
  for (let i = 0; i < 3; i++) if (left[i] !== right[i]) return left[i] - right[i];
  return 0;
}

export function compatible(entry: Entry, skillVersion: string): boolean {
  return compareVersions(skillVersion, entry.compatibility.skillMin) >= 0 && compareVersions(skillVersion, entry.compatibility.skillBelow) < 0;
}

export function latest(snapshot: Snapshot): Entry[] {
  const byId = new Map<string, Entry>();
  for (const entry of snapshot.items) {
    const current = byId.get(entry.id);
    if (!current || compareVersions(entry.version, current.version) > 0) byId.set(entry.id, entry);
  }
  return [...byId.values()].sort((a, b) => (a.id < b.id ? -1 : 1));
}

export function summarize(entry: Entry) {
  const { files, ...rest } = entry;
  return rest;
}

export function ref(entry: Entry) {
  return { id: entry.id, version: entry.version, itemSha256: entry.itemSha256 };
}

function fingerprint(text: string) {
  let hash = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) hash = Math.imul(hash ^ text.charCodeAt(i), 0x01000193);
  return (hash >>> 0).toString(16).padStart(8, "0");
}

function page(snapshot: Snapshot, entries: Entry[], query: unknown, cursor: string | undefined, limit: number) {
  let offset = 0;
  const tag = snapshot.snapshotId.slice(0, 12) + fingerprint(JSON.stringify(query));
  if (cursor !== undefined) {
    const match = /^([0-9a-f]{20})\.(\d{1,4})$/.exec(cursor);
    if (!match || match[1] !== tag) throw new CatalogError("The cursor is not valid for this query and catalog snapshot. Call again without a cursor.");
    offset = Number(match[2]);
  }
  const next = offset + limit;
  return {
    snapshotId: snapshot.snapshotId,
    total: entries.length,
    items: entries.slice(offset, next).map(summarize),
    ...(next < entries.length ? { nextCursor: `${tag}.${next}` } : {}),
  };
}

export function list(snapshot: Snapshot, input: { kind?: Kind; cursor?: string; limit?: number }) {
  const entries = latest(snapshot).filter((e) => !input.kind || e.kind === input.kind);
  return page(snapshot, entries, ["list", input.kind], input.cursor, input.limit ?? 20);
}

export function search(snapshot: Snapshot, input: { keywords?: string[]; kind?: Kind; tags?: string[]; cursor?: string; limit?: number }) {
  const matches = latest(snapshot).filter((e) => {
    const tags = [...e.goals, ...e.feelings, ...e.formats];
    if (input.tags && !input.tags.every((t) => tags.includes(t))) return false;
    const haystack = [e.id, e.title, e.summary, ...e.goals, ...e.feelings].join(" ").toLowerCase();
    return !input.keywords || input.keywords.every((k) => haystack.includes(k));
  });
  const entries = matches.filter((e) => !input.kind || e.kind === input.kind);
  const result = page(snapshot, entries, ["search", input.kind, input.tags, input.keywords], input.cursor, input.limit ?? 20);
  if (entries.length > 0 || matches.length === 0) return result;
  const others = matches.slice(0, 5).map((e) => e.id);
  return { ...result, hint: `No ${input.kind} matches these filters. Other kinds do (${others.join(", ")}): search again without kind.` };
}

export function get(snapshot: Snapshot, input: { id: string; version?: string; skillVersion?: string }) {
  const versions = snapshot.items.filter((e) => e.id === input.id).sort((a, b) => compareVersions(b.version, a.version));
  if (versions.length === 0) throw new CatalogError("No item has this id. Use list_catalog to see the ids.");
  const available = versions.map((e) => e.version);
  let entry: Entry | undefined;
  if (input.version) {
    entry = versions.find((e) => e.version === input.version);
    if (!entry) throw new CatalogError(`This version is not published. Available: ${available.join(", ")}.`);
    if (input.skillVersion && !compatible(entry, input.skillVersion)) {
      throw new CatalogError(`This version needs a skill from ${entry.compatibility.skillMin} and below ${entry.compatibility.skillBelow}.`);
    }
  } else {
    entry = versions.find((e) => !input.skillVersion || compatible(e, input.skillVersion));
    if (!entry) throw new CatalogError("No published version of this item is compatible with that skill version.");
  }
  return { snapshotId: snapshot.snapshotId, availableVersions: available, item: entry };
}

interface Wish {
  recipe?: string;
  goals?: string[];
  feelings?: string[];
  style?: string;
  skillVersion?: string;
  limit?: number;
}

export function recommend(snapshot: Snapshot, input: Wish) {
  if (!input.recipe && !input.goals?.length) throw new CatalogError("Send a recipe or at least one goal.");
  const usable = snapshot.items.filter((e) => !input.skillVersion || compatible(e, input.skillVersion));
  const entries = latest({ ...snapshot, items: usable });
  const goals = input.goals ?? [];
  const feelings = input.feelings ?? [];
  const shared = (a: string[], b: string[]) => a.filter((x) => b.includes(x));

  const recipes = entries.filter(
    (e) => e.kind === "recipe" && (input.recipe ? e.id === `recipe-${input.recipe}` : shared(e.goals, goals).length > 0),
  );
  let styles = entries.filter((e) => e.kind === "style");
  if (input.style) styles = styles.filter((e) => e.id === `style-${input.style}`);
  else if (feelings.length) styles = styles.filter((e) => shared(e.feelings, feelings).length > 0);
  else styles = styles.filter((e) => e.id === "style-bold");
  const packs = entries.filter((e) => e.kind === "pack");

  const combinations = recipes.flatMap((recipe) =>
    styles.map((style) => {
      const format = recipe.formats[0];
      const pack = packs
        .filter((p) => p.formats.includes(format) && (input.style === undefined || input.style === "byos"))
        .map((p) => ({ p, score: shared(p.goals, goals).length + shared(p.feelings, feelings).length }))
        .filter((c) => c.score > 0 || input.style === "byos")
        .sort((a, b) => b.score - a.score || (a.p.id < b.p.id ? -1 : 1))[0];
      const goalHits = shared(recipe.goals, goals);
      const feelingHits = shared(style.feelings, feelings);
      const reasons = [
        input.recipe ? `recipe ${input.recipe} was requested` : `recipe serves ${goalHits.join(", ")}`,
        input.style ? `style ${input.style} was requested and stays as chosen` : feelingHits.length ? `style carries ${feelingHits.join(", ")}` : "bold is the skill default when no style or feeling is named",
      ];
      if (pack) reasons.push(pack.score > 0 ? `pack supports ${format} and matches the request` : `pack supports ${format}`);
      else if (input.style === "byos") reasons.push(`no catalog pack supports ${format}`);
      if (input.style && input.style !== "mixxed-feel" && feelings.length) {
        reasons.push("feelings on top of a chosen style only vary texture, effects, motion and rhythm, and only when the user asks for an overlay");
      }
      return {
        recipe: ref(recipe),
        style: ref(style),
        ...(pack ? { pack: ref(pack.p) } : {}),
        score: goalHits.length * 3 + feelingHits.length * 2 + (pack ? pack.score : 0),
        reasons,
      };
    }),
  );
  combinations.sort((a, b) => b.score - a.score || (a.recipe.id + a.style.id < b.recipe.id + b.style.id ? -1 : 1));
  return { snapshotId: snapshot.snapshotId, combinations: combinations.slice(0, input.limit ?? 3) };
}
