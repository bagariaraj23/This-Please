import { Prisma } from "@prisma/client";
import { prisma } from "@/lib/prisma";
import { AppError, ConflictError } from "@/lib/errors";

/**
 * Safe retries for creates. A phone on a bad connection may send "make this event" twice, and the first
 * response may have been lost. If the request carries an `Idempotency-Key`, the first attempt claims the key,
 * does the work, and stores the answer; any retry gets that same answer back instead of a second event.
 *
 * The claim is written before the work, so two requests that arrive at the same moment cannot both run:
 * one inserts the row, the other hits the unique key and is told to retry shortly.
 */
const KEY_PATTERN = /^[A-Za-z0-9_-]{8,64}$/;
const KEEP_MS = 24 * 60 * 60 * 1000;

export type Stored = { status: number; body: unknown };

export function idempotencyKey(request: Request): string | null {
  const raw = request.headers.get("idempotency-key");
  if (raw === null) return null;
  if (!KEY_PATTERN.test(raw)) throw new AppError("Idempotency-Key must be 8 to 64 letters, digits, dashes or underscores.", 400);
  return raw;
}

export async function withIdempotency(
  key: string | null,
  userId: string,
  route: string,
  run: () => Promise<Stored>,
): Promise<Stored & { replayed: boolean }> {
  if (!key) return { ...(await run()), replayed: false };

  try {
    await prisma.idempotencyKey.create({ data: { userId, key, route, status: 0, body: {} } });
  } catch (err) {
    if (!(err instanceof Prisma.PrismaClientKnownRequestError) || err.code !== "P2002") throw err;
    const seen = await prisma.idempotencyKey.findUnique({ where: { userId_key: { userId, key } } });
    if (!seen) throw new ConflictError("Try again in a moment.");
    if (seen.route !== route) throw new AppError("That Idempotency-Key was used for a different request.", 422);
    if (seen.status === 0) throw new ConflictError("That request is still being processed. Try again in a moment.");
    return { status: seen.status, body: seen.body, replayed: true };
  }

  try {
    const result = await run();
    await prisma.idempotencyKey.update({
      where: { userId_key: { userId, key } },
      data: { status: result.status, body: result.body as Prisma.InputJsonValue },
    });
    // Old keys are cleared now and then, so the table stays small without a scheduler.
    if (Math.random() < 0.02) void prisma.idempotencyKey.deleteMany({ where: { createdAt: { lt: new Date(Date.now() - KEEP_MS) } } }).catch(() => undefined);
    return { ...result, replayed: false };
  } catch (err) {
    // The work failed, so release the claim and let the client try again for real.
    await prisma.idempotencyKey.delete({ where: { userId_key: { userId, key } } }).catch(() => undefined);
    throw err;
  }
}
