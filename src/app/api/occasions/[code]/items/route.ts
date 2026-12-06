import { z } from "zod";
import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { rememberProductImage } from "@/lib/item-image";
import { addItem } from "@/lib/occasions";
import { assertPublicUrl, normalizeProductLink } from "@/lib/unfurl";
import { rupeesToPaise } from "@/lib/money";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

function itemError(body: unknown) {
  const record = body && typeof body === "object" ? (body as { title?: unknown; amountRupees?: unknown }) : {};
  const title = typeof record.title === "string" ? record.title.trim() : "";
  const amount = record.amountRupees;
  const titleOk = title.length >= 2;
  const amountOk = typeof amount === "number" && Number.isInteger(amount) && amount >= 1;
  if (titleOk && !amountOk) return "Add the price in rupees.";
  if (!titleOk && amountOk) return "Add a name for the wish.";
  return "Add a name and a price.";
}

const bodySchema = z.object({
  title: z.string().trim().min(2).max(80),
  url: z.string().max(2000).optional().default(""),
  imageUrl: z.string().max(2000).optional().default(""),
  merchant: z.string().max(80).optional().default(""),
  note: z.string().max(240).optional().default(""),
  amountRupees: z.number().int().min(1).max(1000000),
  kind: z.enum(["EXCLUSIVE", "GOAL"]).default("EXCLUSIVE"),
  priority: z.enum(["MUST", "NICE"]).default("NICE"),
});

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to add a wish.", 401);
  const { code } = await context.params;
  const occasion = await prisma.occasion.findUnique({ where: { code } });
  if (!occasion) return error("That occasion link does not exist.", 404);
  const allowed = viewer.id === occasion.organizerId || viewer.id === occasion.honoreeId;
  if (!allowed) return error("Only the receiver or the organizer can add wishes.", 403);
  if (occasion.status === "SETTLED") return error("This occasion is already wrapped up.");
  if (!(await rateLimit(`item:${viewer.id}:${clientAddress(request)}`, 20, 60 * 60 * 1000))) {
    return error("Too many gifts. Wait a while.", 429);
  }

  const body = await request.json().catch(() => null);
  const parsed = bodySchema.safeParse(body);
  if (!parsed.success) return error(itemError(body));

  let imageUrl = "";
  if (parsed.data.imageUrl) {
    try {
      imageUrl = await assertPublicUrl(parsed.data.imageUrl);
    } catch {
      imageUrl = "";
    }
  }
  let item;
  try {
    item = await addItem({
    occasionId: occasion.id,
    ownerId: occasion.honoreeId ?? viewer.id,
    title: parsed.data.title,
    url: normalizeProductLink(parsed.data.url),
    imageUrl,
    merchant: parsed.data.merchant,
    note: parsed.data.note,
    amountPaise: rupeesToPaise(parsed.data.amountRupees),
    kind: parsed.data.kind,
    priority: parsed.data.priority,
  });
  } catch (err) {
    return fromError(err);
  }
  if (item.imageUrl) await rememberProductImage(item.id, item.imageUrl);
  return json({ id: item.id }, 201);
}
