import { z } from "zod";
import { ValidationError } from "@/lib/errors";
import { addAgendaItem } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

const body = z.object({ at: z.string().max(20).optional(), title: z.string().trim().min(1).max(100), details: z.string().max(240).optional() });

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return plannerAction(request, context, { name: "agenda", limit: 120, windowMs: 60 * 60 * 1000, status: 201 }, async ({ viewer, code, body: raw }) => {
    const parsed = body.safeParse(raw);
    if (!parsed.success) throw new ValidationError("Give the agenda item a title.");
    return addAgendaItem(code, viewer, parsed.data);
  });
}
