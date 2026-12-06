import { z } from "zod";
import { prisma } from "@/lib/prisma";
import { AuthService, forgetViewer, getViewer, sessionUserSelect, slugify, toPublicUser } from "@/lib/auth";
import { blockedOrigin, error, fromError, withSession } from "@/lib/http";
import { passwordSchema } from "@/lib/password-policy";
import { cleanText } from "@/lib/security";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

const bodySchema = z.object({
  displayName: z.string().trim().min(2, "Name must be at least 2 characters.").max(60, "That name is too long."),
  handle: z.string().trim().min(2, "Choose a name for your page.").max(40),
  password: passwordSchema,
});

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  const viewer = await getViewer(request);
  if (!viewer) return error("Sign in first.", 401);
  if (!(await rateLimit(`complete:${viewer.id}:${clientAddress(request)}`, 12, 60 * 60 * 1000))) {
    return error("Too many attempts. Wait a little, then try again.", 429);
  }
  if (viewer.accountReady) return error("This account is already set up.", 409);

  const parsed = bodySchema.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return error(parsed.error.issues[0]?.message ?? "Check your name, page name, and password.");

  const handle = slugify(parsed.data.handle);
  if (handle.length < 2) return error("Use letters or numbers for the page name.");
  const displayName = cleanText(parsed.data.displayName, 60);
  if (displayName.length < 2) return error("Name must be at least 2 characters.");

  try {
    const taken = await prisma.user.findUnique({ where: { handle }, select: { id: true } });
    if (taken && taken.id !== viewer.id) return error("That page name is already taken.", 409);

    const user = await prisma.user.update({
      where: { id: viewer.id },
      data: {
        displayName,
        handle,
        passwordHash: await AuthService.hashPassword(parsed.data.password),
        accountReady: true,
      },
      select: sessionUserSelect,
    });
    forgetViewer(user.id);
    const accessToken = AuthService.generateAccessToken(user);
    const refreshToken = AuthService.generateRefreshToken(user);
    await AuthService.storeRefreshToken(user.id, refreshToken);
    return withSession({ user: toPublicUser(user), accessToken, refreshToken }, accessToken, refreshToken);
  } catch (err) {
    if (typeof err === "object" && err !== null && "code" in err && (err as { code: string }).code === "P2002") {
      return error("That page name is already taken.", 409);
    }
    return fromError(err);
  }
}
