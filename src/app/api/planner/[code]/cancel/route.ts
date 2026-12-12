import { cancelPlannerEvent } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return plannerAction(request, context, { name: "cancel", limit: 20, windowMs: 60 * 60 * 1000 }, async ({ viewer, code }) => {
    await cancelPlannerEvent(code, viewer);
  });
}
