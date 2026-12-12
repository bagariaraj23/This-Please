import { getViewer } from "@/lib/auth";
import { error, fromError, json } from "@/lib/http";
import { rateLimit } from "@/lib/rate-limit";
import { getSantaView } from "@/lib/santa";

export async function GET(request: Request, context: { params: Promise<{ code: string }> }) {
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to open a Secret Santa.", 401);
  // A short code could be guessed, so lookups are limited per person.
  if (!(await rateLimit(`santa-view:${viewer.id}`, 120, 60 * 1000))) return error("Too many tries. Wait a moment.", 429);
  const { code } = await context.params;
  try {
    return json(await getSantaView(code, viewer));
  } catch (err) {
    return fromError(err);
  }
}
