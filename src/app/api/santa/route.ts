import { z } from "zod";
import { getViewer } from "@/lib/auth";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { rupeesToPaise } from "@/lib/money";
import { rateLimit } from "@/lib/rate-limit";
import { idempotencyKey, withIdempotency } from "@/lib/idempotency";
import { createSantaEvent, listSantaEvents } from "@/lib/santa";

const bodySchema = z.object({
  title: z.string().trim().min(3).max(80),
  note: z.string().max(280).optional().default(""),
  budgetRupees: z.number().int().min(10).max(100000).nullable().optional(),
  exchangeAt: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional(),
  /** Which festival's exchange to make. Unknown values become the original, Christmas. */
  kind: z.string().max(30).optional(),
});

export async function GET(request: Request) {
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to see your Secret Santa events.", 401);
  return json({ events: await listSantaEvents(viewer.id) });
}

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to start a Secret Santa.", 401);
  if (!(await rateLimit(`santa-new:${viewer.id}`, 8, 60 * 60 * 1000))) return error("Too many new events. Wait a while.", 429);
  const parsed = bodySchema.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return error("Name the event. A budget, if you add one, is in whole rupees.");
  try {
    // A retry with the same Idempotency-Key returns the first answer instead of making a second event.
    const result = await withIdempotency(idempotencyKey(request), viewer.id, "POST /api/santa", async () => {
      const event = await createSantaEvent(viewer, {
        title: parsed.data.title,
        note: parsed.data.note,
        budgetPaise: parsed.data.budgetRupees ? rupeesToPaise(parsed.data.budgetRupees) : null,
        exchangeAt: parsed.data.exchangeAt ?? null,
        kind: parsed.data.kind ?? null,
      });
      return { status: 201, body: { code: event.code } };
    });
    return json(result.body, result.status);
  } catch (err) {
    return fromError(err);
  }
}
