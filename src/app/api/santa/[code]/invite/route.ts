import { santaAction } from "@/lib/santa-route";
import { ValidationError } from "@/lib/errors";
import { inviteToSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "invite", limit: 30, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    const handle = typeof body.handle === "string" ? body.handle : "";
    if (handle.trim().length < 2) throw new ValidationError("Enter their page name.");
    await inviteToSanta(code, viewer, handle);
  });
}
