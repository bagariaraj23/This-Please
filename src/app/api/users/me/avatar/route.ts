import { prisma } from "@/lib/prisma";
import { forgetViewer, getViewer } from "@/lib/auth";
import { cacheDel } from "@/lib/cache";
import { sniffImage, stripImageMetadata } from "@/lib/avatar";
import { destroyPrivateImage, uploadPrivateImage } from "@/lib/cloudinary";
import { blockedOrigin, error, json } from "@/lib/http";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  if (!(await rateLimit(`avatar:${viewer.id}:${clientAddress(request)}`, 12, 60 * 60 * 1000))) {
    return error("Too many pictures. Wait a little.", 429);
  }

  const form = await request.formData().catch(() => null);
  const file = form?.get("photo");
  if (!(file instanceof File)) return error("Choose a picture.");
  if (file.size > 1_200_000) return error("Use a picture under 1.2 MB.");
  const cleaned = stripImageMetadata(new Uint8Array(await file.arrayBuffer()));
  const type = cleaned ? sniffImage(cleaned) : null;
  if (!cleaned || !type) return error("Use a JPEG, PNG, or WebP picture.");

  const current = await prisma.user.findUnique({ where: { id: viewer.id }, select: { avatarPublicId: true } });
  let publicId = "";
  try {
    publicId = await uploadPrivateImage("avatars", viewer.id, cleaned, type);
  } catch {
    publicId = "";
  }
  await prisma.user.update({
    where: { id: viewer.id },
    data: {
      avatarBytes: publicId ? null : Buffer.from(cleaned),
      avatarType: type,
      avatarPublicId: publicId,
    },
  });
  if (publicId && current?.avatarPublicId && current.avatarPublicId !== publicId) {
    await destroyPrivateImage(current.avatarPublicId);
  }
  forgetViewer(viewer.id);
  await cacheDel(`profile:${viewer.handle}`);
  return json({ hasAvatar: true });
}

export async function DELETE(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  const current = await prisma.user.findUnique({ where: { id: viewer.id }, select: { avatarPublicId: true } });
  if (current?.avatarPublicId) await destroyPrivateImage(current.avatarPublicId);
  await prisma.user.update({
    where: { id: viewer.id },
    data: { avatarBytes: null, avatarType: "", avatarPublicId: "" },
  });
  forgetViewer(viewer.id);
  await cacheDel(`profile:${viewer.handle}`);
  return json({ hasAvatar: false });
}
