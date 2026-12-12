import { getViewer, type PublicUser } from "@/lib/auth";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

type Ctx = { params: Promise<{ code: string; id?: string }> };

/** Shared guard for the Event Planner write routes: CSRF, sign-in, a rate limit, then the work. */
export async function plannerAction(
  request: Request,
  context: Ctx,
  opts: { name: string; limit: number; windowMs: number; status?: number },
  run: (input: { viewer: PublicUser; code: string; id: string | null; body: Record<string, unknown> }) => Promise<unknown>,
) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  if (!(await rateLimit(`planner-${opts.name}:${viewer.id}:${clientAddress(request) ?? ""}`, opts.limit, opts.windowMs))) {
    return error("Too many tries. Wait a little.", 429);
  }
  const { code, id } = await context.params;
  const raw = request.method === "DELETE" ? {} : await request.json().catch(() => ({}));
  const body = raw && typeof raw === "object" ? (raw as Record<string, unknown>) : {};
  try {
    const result = await run({ viewer, code, id: id ?? null, body });
    return json(result ?? { ok: true }, opts.status ?? 200);
  } catch (err) {
    return fromError(err);
  }
}
