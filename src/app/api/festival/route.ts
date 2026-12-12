import { createHash } from "node:crypto";
import { NextResponse } from "next/server";
import { FESTIVALS, devToolsEnabled, registry, resolveFestival, todayInIndia } from "@/lib/festivals";

/**
 * Which festival the app and site are dressed for today. The server decides, so every device agrees.
 * Read-heavy and the same for everyone, so it is cached (CDN and browser) and answers 304 to a repeat
 * request. If this is ever unreachable the clients fall back to their bundled copy of the registry and
 * the same date rule, so the centre button never goes missing.
 *
 * Overrides, in order: ?festival= or the uphaar_dev_festival cookie (only where dev tools are on),
 * then the UPHAAR_FESTIVAL setting on the server, then the calendar.
 */
export function GET(request: Request) {
  const url = new URL(request.url);
  const devTools = devToolsEnabled();
  const cookie = /(?:^|;\s*)uphaar_dev_festival=([a-z]+)/.exec(request.headers.get("cookie") ?? "")?.[1];
  const dev = devTools ? url.searchParams.get("festival") ?? cookie ?? null : null;
  const resolved = resolveFestival({ day: todayInIndia(), env: process.env.UPHAAR_FESTIVAL, dev, devTools });

  const body = {
    version: registry.version,
    day: todayInIndia(),
    source: resolved.source,
    active: resolved.festival,
    devTools,
    // Only a developer needs the whole list, for the switcher.
    festivals: devTools ? FESTIVALS.map((f) => ({ id: f.id, name: f.name, emoji: f.emoji })) : undefined,
  };
  const text = JSON.stringify(body);
  const etag = `"${createHash("sha1").update(text).digest("base64url").slice(0, 22)}"`;
  // A developer's override is theirs alone, so it is never shared. Everyone else gets the same answer, so it is.
  const personal = devTools;
  const headers: Record<string, string> = {
    etag,
    "cache-control": personal ? "private, no-store" : "public, max-age=300, stale-while-revalidate=3600",
    ...(personal ? { vary: "cookie" } : {}),
  };
  if (!personal && request.headers.get("if-none-match") === etag) return new NextResponse(null, { status: 304, headers });
  return new NextResponse(text, { headers: { ...headers, "content-type": "application/json" } });
}
