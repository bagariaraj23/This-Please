import { z } from "zod";
import { getViewer } from "@/lib/auth";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { rateLimit, rateLimitAddress } from "@/lib/rate-limit";
import { unfurlProduct } from "@/lib/unfurl";

const bodySchema = z.object({
  url: z.string().trim().min(4).max(2000),
});

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to add a product.", 401);
  if (!(await rateLimit(`unfurl:${viewer.id}`, 30, 60 * 60 * 1000)) || !(await rateLimitAddress(request, "unfurl-ip", 40, 60 * 60 * 1000))) {
    return error("Too many product links. Wait a little, or type the name and price.", 429);
  }

  const parsed = bodySchema.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return error("Paste a product link.");

  try {
    return json(await unfurlProduct(parsed.data.url));
  } catch (err) {
    return fromError(err);
  }
}
