import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { deliverStoredImage } from "@/lib/cloudinary";
import { profileVisibleTo } from "@/lib/visibility";
import { santaMates } from "@/lib/santa";

export async function GET(request: Request, context: { params: Promise<{ handle: string }> }) {
  const { handle } = await context.params;
  const viewer = await getViewer(request);
  const user = await prisma.user.findUnique({
    where: { handle },
    select: { id: true, listed: true, avatarBytes: true, avatarType: true, avatarPublicId: true },
  });
  if (!user?.avatarType || !(user.avatarBytes || user.avatarPublicId) || !((await profileVisibleTo(viewer?.id ?? null, user)) || (await santaMates(viewer?.id ?? null, user.id)))) {
    return new Response(null, { status: 404 });
  }
  const delivered = deliverStoredImage({
    bytes: user.avatarBytes ? new Uint8Array(user.avatarBytes) : null,
    type: user.avatarType,
    publicId: user.avatarPublicId,
    shared: user.listed,
  });
  return delivered ?? new Response(null, { status: 404 });
}
