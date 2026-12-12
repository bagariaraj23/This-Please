import { santaAction } from "@/lib/santa-route";
import { ValidationError } from "@/lib/errors";
import { removeSantaMember } from "@/lib/santa";

/** Organizer removes someone. Uses POST with a body so the Flutter client and browsers behave the same. */
export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "remove", limit: 30, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, body }) => {
    const handle = typeof body.handle === "string" ? body.handle : "";
    if (!handle) throw new ValidationError("Pick someone to remove.");
    await removeSantaMember(code, viewer, handle);
  });
}
