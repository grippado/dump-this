import { describe, expect, it, vi } from "vitest";

describe("warm up", () => {
  it("gets a successful answer to every request", async () => {
    const { warmUp } = await import("../src/warm-up");
    const answers = (await warmUp()) as { id: number; error?: unknown; result?: { isError?: boolean } }[];
    expect(answers.map((a) => a.id)).toEqual([0, 1, 2, 3]);
    for (const answer of answers) {
      expect(answer.error).toBeUndefined();
      expect(answer.result).toBeDefined();
      expect(answer.result?.isError).toBeFalsy();
    }
  });
  it("runs once while the worker module loads", async () => {
    vi.resetModules();
    const warmUp = vi.fn(async () => []);
    vi.doMock("../src/warm-up", () => ({ warmUp }));
    await import("../src/worker");
    expect(warmUp).toHaveBeenCalledTimes(1);
    vi.doUnmock("../src/warm-up");
  });
});
