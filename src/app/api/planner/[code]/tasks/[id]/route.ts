import { z } from "zod";
import { ValidationError } from "@/lib/errors";
import { removeTask, updateTask } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

const patch = z.object({ done: z.boolean().optional(), title: z.string().trim().min(1).max(100).optional() });
type Ctx = { params: Promise<{ code: string; id: string }> };

export async function PATCH(request: Request, context: Ctx) {
  return plannerAction(request, context, { name: "task-edit", limit: 400, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, id, body }) => {
    const parsed = patch.safeParse(body);
    if (!parsed.success) throw new ValidationError("Nothing to change.");
    await updateTask(code, viewer, id ?? "", parsed.data);
  });
}

export async function DELETE(request: Request, context: Ctx) {
  return plannerAction(request, context, { name: "task-del", limit: 200, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, id }) => {
    await removeTask(code, viewer, id ?? "");
  });
}
