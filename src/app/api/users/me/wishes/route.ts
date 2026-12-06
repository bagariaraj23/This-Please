import { z } from "zod";
import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { cacheDel } from "@/lib/cache";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { bandForAmount, rupeesToPaise } from "@/lib/money";
import { rememberProductImage } from "@/lib/item-image";
import { assertPublicUrl, normalizeProductLink } from "@/lib/unfurl";
import { cleanText, requireSafeHttpUrl } from "@/lib/security";
import { STANDING_WISH_CAP } from "@/lib/limits";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

function wishError(body: unknown) {
  const record = body && typeof body === "object" ? (body as { title?: unknown; amountRupees?: unknown }) : {};
  const title = typeof record.title === "string" ? record.title.trim() : "";
  const amount = record.amountRupees;
  const titleOk = title.length >= 2;
  const amountOk = typeof amount === "number" && Number.isInteger(amount) && amount >= 1;
  if (titleOk && !amountOk) return "Add the price in rupees.";
  if (!titleOk && amountOk) return "Add a name for the wish.";
  return "Add a name and a price for the wish.";
}

const bodySchema = z.object({
  title: z.string().trim().min(2).max(80),
  url: z.string().max(2000).optional().default(""),
  imageUrl: z.string().max(2000).optional().default(""),
  merchant: z.string().max(80).optional().default(""),
  note: z.string().max(240).optional().default(""),
  amountRupees: z.number().int().min(1).max(500000),
});

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  if (!(await rateLimit(`wish:${viewer.id}:${clientAddress(request)}`, 12, 60 * 60 * 1000))) {
    return error("Too many wishes. Wait a while.", 429);
  }
  const held = await prisma.wishlistItem.count({
    where: { ownerId: viewer.id, occasionId: null, status: { not: "REMOVED" } },
  });
  if (held >= STANDING_WISH_CAP) return error(`A shelf holds ${STANDING_WISH_CAP} wishes. Remove one to add another.`);
  const body = await request.json().catch(() => null);
  const parsed = bodySchema.safeParse(body);
  if (!parsed.success) return error(wishError(body));
  let amountPaise: number;
  let url = "";
  let imageUrl = "";
  try {
    amountPaise = rupeesToPaise(parsed.data.amountRupees);
    url = requireSafeHttpUrl(normalizeProductLink(parsed.data.url));
  } catch (err) {
    return fromError(err);
  }
  if (parsed.data.imageUrl) {
    try {
      imageUrl = await assertPublicUrl(parsed.data.imageUrl);
    } catch {
      imageUrl = "";
    }
  }
  const wish = await prisma.wishlistItem.create({
    data: {
      ownerId: viewer.id,
      title: cleanText(parsed.data.title, 80),
      url,
      imageUrl,
      merchant: cleanText(parsed.data.merchant, 80),
      note: cleanText(parsed.data.note, 240),
      amountPaise,
      kind: "EXCLUSIVE",
      priceBand: bandForAmount(amountPaise, "EXCLUSIVE"),
    },
  });
  const kept = imageUrl ? await rememberProductImage(wish.id, imageUrl) : false;
  await cacheDel(`profile:${viewer.handle}`);
  return json({
    wish: {
      id: wish.id,
      title: wish.title,
      url: wish.url,
      imageUrl: kept ? `/api/items/${wish.id}/image` : wish.imageUrl,
      merchant: wish.merchant,
      note: wish.note,
      amountPaise: wish.amountPaise,
      status: wish.status,
    },
  }, 201);
}
