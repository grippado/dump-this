import { InMemoryTransport } from "@modelcontextprotocol/server";
import snapshot from "../../marketplace/snapshot/v1.json";
import { createServer } from "./server";

const REQUESTS = [
  ["initialize", { protocolVersion: "2025-11-25", capabilities: {}, clientInfo: { name: "warm-up", version: "0" } }],
  ["tools/list", {}],
  ["tools/call", { name: "list_catalog", arguments: { limit: 1 } }],
  ["tools/call", { name: "get_catalog_item", arguments: { id: snapshot.items[0].id } }],
] as const;

export async function warmUp(): Promise<unknown[]> {
  const server = createServer(snapshot);
  const [client, side] = InMemoryTransport.createLinkedPair();
  const answers: unknown[] = [];
  let answered = () => {};
  client.onmessage = (message) => {
    answers.push(message);
    answered();
  };
  await server.connect(side);
  await client.start();
  for (const [id, [method, params]] of REQUESTS.entries()) {
    const next = new Promise<void>((resolve) => (answered = resolve));
    await client.send({ jsonrpc: "2.0", id, method, params });
    await next;
  }
  await server.close();
  return answers;
}
