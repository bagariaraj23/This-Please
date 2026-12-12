import { santaAction } from "@/lib/santa-route";
import { joinSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "join", limit: 20, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    void body;
    return { code: await joinSanta(code, viewer) };
  });
}
