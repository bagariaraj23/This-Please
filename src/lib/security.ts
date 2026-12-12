import { safeNext } from "@/lib/safe-next";
import { createHash, timingSafeEqual } from "node:crypto";
import { AuthorizationError, ValidationError } from "@/lib/errors";
import { allowedCorsOrigin } from "@/lib/http-policy";

const CHIP_MIN_RUPEES = 10;
const CHIP_MAX_RUPEES = 500_000;

export function hashToken(value: string) {
  return createHash("sha256").update(value).digest("hex");
}

/** Constant-time compare that does not throw when the lengths differ. */
export function safeEqual(left: string, right: string) {
  const a = Buffer.from(left);
  const b = Buffer.from(right);
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}

export function cleanText(value: string, max: number) {
  return value.replace(/[\u0000-\u001F\u007F<>]/g, "").trim().slice(0, max);
}

/**
 * Product links are opened in the browser. Only http(s) is allowed.
 * javascript:, data:, and credentialed URLs are rejected.
 */
export function safeHttpUrl(input: string | null | undefined): string | null {
  const trimmed = (input ?? "").trim();
  if (!trimmed) return null;
  let url: URL;
  try {
    url = new URL(trimmed);
  } catch {
    return null;
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") return null;
  if (url.username || url.password) return null;
  return url.toString();
}

/**
 * A same-site path for the refresh redirect. Tabs, returns, and encoded
 * versions of them are rejected, because the URL parser deletes them and can
 * turn "/\\t/evil.com" into a redirect off this site.
 */
export function safeNextPath(value: string | null) {
  return safeNext(value, "/home");
}

export function requireSafeHttpUrl(input: string | null | undefined) {
  const trimmed = (input ?? "").trim();
  if (!trimmed) return "";
  const safe = safeHttpUrl(trimmed);
  if (!safe) {
    throw new ValidationError("Links have to start with http:// or https://.");
  }
  return safe;
}

/** Whole rupees only. Paise are derived on the server, never trusted from the client. */
export function parseChipRupees(amount: number) {
  if (!Number.isInteger(amount) || amount < CHIP_MIN_RUPEES || amount > CHIP_MAX_RUPEES) {
    throw new ValidationError(`Chip in between ₹${CHIP_MIN_RUPEES} and ₹${CHIP_MAX_RUPEES}, in whole rupees.`);
  }
  return amount * 100;
}

export function assertBrowserOrigin(request: Request) {
  const origin = request.headers.get("origin");
  if (!origin) {
    const bearer = request.headers.get("authorization")?.toLowerCase().startsWith("bearer ") ?? false;
    const cookie = request.headers.get("cookie") ?? "";
    const sessionCookie = cookie.includes("uphaar_access=") || cookie.includes("uphaar_refresh=");
    if (!bearer && sessionCookie) throw new AuthorizationError("Cross-site request blocked.");
    return;
  }
  let requestHost = "";
  try {
    requestHost = new URL(request.url).host;
  } catch {
    requestHost = "";
  }
  if (!allowedCorsOrigin(origin, [request.headers.get("host"), requestHost])) {
    throw new AuthorizationError("Cross-site request blocked.");
  }
}
