import { getViewer } from "@/lib/auth";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { idempotencyKey, withIdempotency } from "@/lib/idempotency";
import { createPlannerEvent, listPlannerEvents } from "@/lib/planner";
import { plannerBody } from "@/lib/planner-schema";
import { rateLimit } from "@/lib/rate-limit";

export async function GET(request: Request) {
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to see your events.", 401);
  const params = new URL(request.url).searchParams;
  const take = Number(params.get("take") ?? 30);
  return json(await listPlannerEvents(viewer.id, { cursor: params.get("cursor"), take: Number.isFinite(take) ? take : 30, past: params.get("past") === "1" }));
}

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to plan an event.", 401);
  if (!(await rateLimit(`planner-new:${viewer.id}`, 30, 60 * 60 * 1000))) return error("Too many new events. Wait a while.", 429);
  const parsed = plannerBody.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return error("Name the event, pick its type, and give a start time.");
  try {
    const result = await withIdempotency(idempotencyKey(request), viewer.id, "POST /api/planner", async () => {
      const event = await createPlannerEvent(viewer, parsed.data);
      return { status: 201, body: { code: event.code } };
    });
    return json(result.body, result.status);
  } catch (err) {
    return fromError(err);
  }
}
