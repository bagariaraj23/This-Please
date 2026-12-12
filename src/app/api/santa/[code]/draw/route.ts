import { santaAction } from "@/lib/santa-route";
import { drawSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "draw", limit: 10, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    void body;
    await drawSanta(code, viewer);
  });
}
