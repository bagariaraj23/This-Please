import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { sniffImage, stripImageMetadata } from "@/lib/avatar";
import { deliverStoredImage } from "@/lib/cloudinary";
import { itemPhotoAccess, storeItemImage } from "@/lib/item-image";
import { blockedOrigin, error, json } from "@/lib/http";
import { clientAddress, rateLimit } from "@/lib/rate-limit";
import { safeEqual } from "@/lib/security";
import { profileVisibleTo } from "@/lib/visibility";
import { santaSees } from "@/lib/santa";

const MISSING = new Response(null, { status: 404 });

export async function GET(request: Request, context: { params: Promise<{ id: string }> }) {
  const { id } = await context.params;
  const viewer = await getViewer(request);
  const item = await prisma.wishlistItem.findUnique({
    where: { id },
    select: {
      status: true,
      owner: { select: { id: true, listed: true } },
      occasion: { select: { id: true, organizerId: true, honoreeId: true, code: true } },
      image: { select: { bytes: true, type: true, publicId: true } },
    },
  });
  const sniffed = item?.image?.bytes ? sniffImage(new Uint8Array(item.image.bytes)) : null;
  const viewerId = viewer?.id ?? null;
  const personal = Boolean(item && !item.occasion);
  const profileVisible = Boolean(
    personal &&
      item?.owner &&
      ((await profileVisibleTo(viewerId, item.owner)) || (await santaSees(viewerId, item.owner.id))),
  );
  const member = Boolean(
    item?.occasion &&
      viewerId &&
      (await prisma.occasionMember.findUnique({
        where: { occasionId_userId: { occasionId: item.occasion.id, userId: viewerId } },
        select: { userId: true },
      })),
  );
  const onOccasion = Boolean(
    viewerId &&
      item?.occasion &&
      (member || viewerId === item.occasion.organizerId || viewerId === item.occasion.honoreeId || viewerId === item.owner?.id),
  );
  const presented = new URL(request.url).searchParams.get("code");
  const codeMatches = Boolean(item?.occasion && presented && presented.length <= 80 && safeEqual(presented, item.occasion.code));
  const access = itemPhotoAccess({
    status: item?.status ?? "REMOVED",
    hasImage: Boolean(sniffed || item?.image?.publicId),
    personal,
    ownerListed: Boolean(item?.owner?.listed),
    profileVisible,
    onOccasion,
    codeMatches,
  });
  if (!item?.image || access === "hidden") return MISSING;
  const delivered = deliverStoredImage({
    bytes: item.image.bytes ? new Uint8Array(item.image.bytes) : null,
    type: item.image.type,
    publicId: item.image.publicId,
    shared: access === "public",
  });
  return delivered ?? MISSING;
}

export async function POST(request: Request, context: { params: Promise<{ id: string }> }) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  if (!(await rateLimit(`item-image:${viewer.id}:${clientAddress(request)}`, 20, 60 * 60 * 1000))) {
    return error("Too many pictures. Wait a little.", 429);
  }

  const { id } = await context.params;
  const item = await prisma.wishlistItem.findUnique({
    where: { id },
    select: { ownerId: true, status: true, occasion: { select: { organizerId: true, honoreeId: true, status: true } } },
  });
  if (!item || item.status === "REMOVED") return error("That product is no longer listed.", 404);
  if (item.occasion?.status === "SETTLED") return error("This list is already closed.");
  const allowed = item.ownerId === viewer.id || item.occasion?.organizerId === viewer.id || item.occasion?.honoreeId === viewer.id;
  if (!allowed) return error("You can't add a photo to this product.", 403);

  const form = await request.formData().catch(() => null);
  const file = form?.get("photo");
  if (!(file instanceof File)) return error("Choose a picture.");
  if (file.size > 1_200_000) return error("Use a picture under 1.2 MB.");
  const cleaned = stripImageMetadata(new Uint8Array(await file.arrayBuffer()));
  const type = cleaned ? sniffImage(cleaned) : null;
  if (!cleaned || !type) return error("Use a JPEG, PNG, or WebP picture.");

  await storeItemImage(id, cleaned, type);
  return json({ imageUrl: `/api/items/${id}/image` });
}
