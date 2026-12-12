import { NextResponse } from "next/server";
import { z } from "zod";
import { cookies } from "next/headers";
import { ACCESS_COOKIE, REFRESH_COOKIE } from "@/lib/auth";
import { blockedOrigin, error, fromError, withSession } from "@/lib/http";
import { rateLimitAddress } from "@/lib/rate-limit";
import { rotateSession } from "@/lib/rotate-session";
import { safeNextPath } from "@/lib/security";
import { ACCESS_MAX_AGE, REFRESH_MAX_AGE } from "@/lib/session-time";

const bodySchema = z.object({ refreshToken: z.string().min(10).max(4000) }).partial();

function attachSession(response: NextResponse, accessToken: string, refreshToken: string) {
  const secure = process.env.NODE_ENV === "production";
  response.cookies.set(ACCESS_COOKIE, accessToken, { httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: ACCESS_MAX_AGE });
  response.cookies.set(REFRESH_COOKIE, refreshToken, { httpOnly: true, sameSite: "lax", secure, path: "/", maxAge: REFRESH_MAX_AGE });
}

function clearSessionCookies(response: NextResponse) {
  response.cookies.set(ACCESS_COOKIE, "", { httpOnly: true, path: "/", maxAge: 0 });
  response.cookies.set(REFRESH_COOKIE, "", { httpOnly: true, path: "/", maxAge: 0 });
}

export async function POST(request: Request) {
  const blocked = blockedOrigin(request);
  if (blocked) return blocked;
  if (!(await rateLimitAddress(request, "refresh", 60, 15 * 60 * 1000))) {
    return error("Too many refresh attempts.", 429);
  }

  const parsed = bodySchema.safeParse(await request.json().catch(() => ({})));
  const jar = await cookies();
  const refreshToken = parsed.success
    ? parsed.data.refreshToken ?? jar.get(REFRESH_COOKIE)?.value
    : jar.get(REFRESH_COOKIE)?.value;
  if (!refreshToken) return error("Sign in again.", 401);

  try {
    const session = await rotateSession(refreshToken);
    if (session.status !== "ok") return error("Sign in again.", 401);
    return withSession(
      { user: session.user, accessToken: session.accessToken, refreshToken: session.refreshToken },
      session.accessToken,
      session.refreshToken,
    );
  } catch (err) {
    return fromError(err);
  }
}

/** Browser navigations land here when the access cookie has expired and the refresh cookie is still good. */
export async function GET(request: Request) {
  const site = request.headers.get("sec-fetch-site");
  const next = safeNextPath(new URL(request.url).searchParams.get("next"));
  const destination = new URL(next, request.url);
  if (site && site !== "same-origin" && site !== "same-site" && site !== "none") {
    return NextResponse.redirect(destination);
  }
  if (!(await rateLimitAddress(request, "refresh", 60, 15 * 60 * 1000))) {
    return NextResponse.redirect(destination);
  }
  const jar = await cookies();
  const refreshToken = jar.get(REFRESH_COOKIE)?.value;
  if (!refreshToken) return NextResponse.redirect(destination);
  try {
    const session = await rotateSession(refreshToken);
    const response = NextResponse.redirect(destination);
    if (session.status === "race") return response;
    if (session.status !== "ok") {
      clearSessionCookies(response);
      return response;
    }
    attachSession(response, session.accessToken, session.refreshToken);
    return response;
  } catch (err) {
    return fromError(err);
  }
}
