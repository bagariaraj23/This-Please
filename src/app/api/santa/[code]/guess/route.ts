import { santaAction } from "@/lib/santa-route";
import { ValidationError } from "@/lib/errors";
import { guessSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "guess", limit: 20, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    const handle = typeof body.handle === "string" ? body.handle : "";
    if (!handle) throw new ValidationError("Pick someone from the event.");
    await guessSanta(code, viewer, handle);
  });
}
