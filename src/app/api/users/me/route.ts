import { z } from "zod";
import { prisma } from "@/lib/prisma";
import { forgetViewer, getViewer, sessionUserSelect, toPublicUser } from "@/lib/auth";
import { cacheDel } from "@/lib/cache";
import { blockedOrigin, error, fromError, json } from "@/lib/http";
import { cleanText, safeHttpUrl } from "@/lib/security";
import { birthdayFields } from "@/lib/profile";
import { listOccasionsFor } from "@/lib/occasions";

const patchSchema = z.object({
  displayName: z.string().trim().min(2).max(60).optional(),
  bio: z.string().max(280).optional(),
  likes: z.string().max(280).optional(),
  dislikes: z.string().max(280).optional(),
  sizes: z.string().max(120).optional(),
  city: z.string().max(80).optional(),
  giftNote: z.string().max(240).optional(),
  birthdayDay: z.number().int().min(1).max(31).nullable().optional(),
  birthdayMonth: z.number().int().min(1).max(12).nullable().optional(),
  listed: z.boolean().optional(),
});

export async function GET(request: Request) {
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in to see your page.", 401);
  const [occasions, wishes] = await Promise.all([
    listOccasionsFor(viewer.id),
    prisma.wishlistItem.findMany({
      where: { ownerId: viewer.id, occasionId: null, status: { not: "REMOVED" } },
      orderBy: { createdAt: "desc" },
    }),
  ]);
  return json({
    user: viewer,
    occasions,
    wishes: wishes.map((wish) => ({ ...wish, url: safeHttpUrl(wish.url) ?? "" })),
  });
}

export async function PATCH(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  const parsed = patchSchema.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return error("Check the profile fields and try again.");
  let birthday: { birthdayDay: number | null; birthdayMonth: number | null } | undefined;
  if (parsed.data.birthdayDay !== undefined || parsed.data.birthdayMonth !== undefined) {
    try {
      birthday = birthdayFields(parsed.data.birthdayDay, parsed.data.birthdayMonth);
    } catch (err) {
      return fromError(err);
    }
  }
  const user = await prisma.user.update({
    where: { id: viewer.id },
    data: {
      displayName: parsed.data.displayName ? cleanText(parsed.data.displayName, 60) : undefined,
      bio: parsed.data.bio !== undefined ? cleanText(parsed.data.bio, 280) : undefined,
      likes: parsed.data.likes !== undefined ? cleanText(parsed.data.likes, 280) : undefined,
      dislikes: parsed.data.dislikes !== undefined ? cleanText(parsed.data.dislikes, 280) : undefined,
      sizes: parsed.data.sizes !== undefined ? cleanText(parsed.data.sizes, 120) : undefined,
      city: parsed.data.city !== undefined ? cleanText(parsed.data.city, 80) : undefined,
      giftNote: parsed.data.giftNote !== undefined ? cleanText(parsed.data.giftNote, 240) : undefined,
      listed: parsed.data.listed,
      ...birthday,
    },
    select: sessionUserSelect,
  });
  forgetViewer(user.id);
  await cacheDel(`profile:${user.handle}`);
  return json({ user: toPublicUser(user) });
}
