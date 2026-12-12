import { z } from "zod";
import { ValidationError } from "@/lib/errors";
import { rsvpToEvent } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

const rsvpBody = z.object({ status: z.enum(["GOING", "MAYBE", "NO"]), guests: z.number().int().min(0).max(5).optional(), note: z.string().max(140).optional() });

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return plannerAction(request, context, { name: "rsvp", limit: 60, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, body }) => {
    const parsed = rsvpBody.safeParse(body);
    if (!parsed.success) throw new ValidationError("Say whether you are going, maybe, or not.");
    return rsvpToEvent(code, viewer, parsed.data);
  });
}
