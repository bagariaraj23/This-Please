import { getViewer } from "@/lib/auth";
import { error, fromError, json } from "@/lib/http";
import { getPlannerView, updatePlannerEvent } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";
import { plannerBody } from "@/lib/planner-schema";
import { ValidationError } from "@/lib/errors";
import { rateLimit } from "@/lib/rate-limit";

type Ctx = { params: Promise<{ code: string }> };

export async function GET(request: Request, context: Ctx) {
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to open an event.", 401);
  if (!(await rateLimit(`planner-view:${viewer.id}`, 120, 60 * 1000))) return error("Too many tries. Wait a moment.", 429);
  const { code } = await context.params;
  try {
    return json(await getPlannerView(code, viewer));
  } catch (err) {
    return fromError(err);
  }
}

export async function PATCH(request: Request, context: Ctx) {
  return plannerAction(request, context, { name: "edit", limit: 60, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, body }) => {
    const parsed = plannerBody.partial().safeParse(body);
    if (!parsed.success) throw new ValidationError("Check the event details and try again.");
    await updatePlannerEvent(code, viewer, parsed.data);
  });
}
