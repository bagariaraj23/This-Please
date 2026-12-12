import { removeAgendaItem } from "@/lib/planner";
import { plannerAction } from "@/lib/planner-route";

export async function DELETE(request: Request, context: { params: Promise<{ code: string; id: string }> }) {
  return plannerAction(request, context, { name: "agenda-del", limit: 120, windowMs: 60 * 60 * 1000 }, async ({ viewer, code, id }) => {
    await removeAgendaItem(code, viewer, id ?? "");
  });
}
