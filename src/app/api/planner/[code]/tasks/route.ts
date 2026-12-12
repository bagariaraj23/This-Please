import { z } from "zod";
import { ValidationError } from "@/lib/errors";
import { addTask } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

const body = z.object({ title: z.string().trim().min(1).max(100) });

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return plannerAction(request, context, { name: "task", limit: 200, windowMs: 60 * 60 * 1000, status: 201 }, async ({ viewer, code, body: raw }) => {
    const parsed = body.safeParse(raw);
    if (!parsed.success) throw new ValidationError("Write the task.");
    return addTask(code, viewer, parsed.data.title);
  });
}
