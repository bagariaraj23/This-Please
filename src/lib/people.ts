import { prisma } from "@/lib/prisma";
import { slugify } from "@/lib/auth";
import { publicImageUrl } from "@/lib/item-image";
import { safeHttpUrl } from "@/lib/security";

const filled = [
  { bio: { not: "" } },
  { likes: { not: "" } },
  { dislikes: { not: "" } },
  { giftNote: { not: "" } },
  { avatarType: { not: "" } },
  { items: { some: { occasionId: null, status: { not: "REMOVED" as const } } } },
];

export async function peopleFor(viewerId: string, query: string) {
  const text = query.trim();
  const handle = slugify(text);
  const sharedWithViewer = { memberships: { some: { occasion: { members: { some: { userId: viewerId } } } } } };
  const users = await prisma.user.findMany({
    where: {
      AND: [
        { id: { not: viewerId } },
        ...(text
          ? [{
              OR: [
                { displayName: { contains: text, mode: "insensitive" as const } },
                { city: { contains: text, mode: "insensitive" as const } },
                { likes: { contains: text, mode: "insensitive" as const } },
                { dislikes: { contains: text, mode: "insensitive" as const } },
                { bio: { contains: text, mode: "insensitive" as const } },
                ...(handle ? [{ handle: { contains: handle, mode: "insensitive" as const } }] : []),
              ],
            }]
          : []),
        { OR: [sharedWithViewer, { listed: true, OR: filled }] },
      ],
    },
    select: {
      id: true,
      handle: true,
      displayName: true,
      bio: true,
      likes: true,
      dislikes: true,
      city: true,
      giftNote: true,
      avatarType: true,
      birthdayDay: true,
      birthdayMonth: true,
      memberships: {
        where: { occasion: { members: { some: { userId: viewerId } } } },
        select: { occasionId: true },
        take: 1,
      },
      items: {
        where: { occasionId: null, status: { not: "REMOVED" } },
        orderBy: { createdAt: "desc" },
        take: 3,
        select: { id: true, title: true, url: true, imageUrl: true, imageType: true, amountPaise: true, merchant: true },
      },
    },
    take: 48,
  });

  return users
    .map((user) => ({
      handle: user.handle,
      displayName: user.displayName,
      bio: user.bio,
      likes: user.likes,
      dislikes: user.dislikes,
      city: user.city,
      giftNote: user.giftNote,
      hasAvatar: Boolean(user.avatarType),
      birthdayDay: user.birthdayDay,
      birthdayMonth: user.birthdayMonth,
      friend: user.memberships.length > 0,
      wishes: user.items.map((item) => ({
        id: item.id,
        title: item.title,
        url: safeHttpUrl(item.url) ?? "",
        imageUrl: publicImageUrl(item),
        amountPaise: item.amountPaise,
        merchant: item.merchant,
      })),
    }))
    .sort((a, b) => Number(b.friend) - Number(a.friend) || a.displayName.localeCompare(b.displayName));
}
