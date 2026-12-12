import { santaAction } from "@/lib/santa-route";
import { setSantaIntent } from "@/lib/santa";

/** A person's note to their giver: a wish, a resolution, a colour. */
export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "intent", limit: 60, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, body }) => {
    const text = typeof body.text === "string" ? body.text : "";
    return { intent: await setSantaIntent(code, viewer, text) };
  });
}
