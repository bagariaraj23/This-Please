export function securityHeaders(host: string | null) {
  const headers: Record<string, string> = {
    "x-content-type-options": "nosniff",
    "x-frame-options": "DENY",
    "referrer-policy": "strict-origin-when-cross-origin",
    // Lets the Google sign-in popup send its result back to this page.
    "cross-origin-opener-policy": "same-origin-allow-popups",
    "permissions-policy": "camera=(), microphone=(), geolocation=()",
    "content-security-policy":
      "frame-ancestors 'none'; base-uri 'self'; object-src 'none'; form-action 'self' https://api.razorpay.com",
  };
  const name = host?.split(":")[0] ?? "";
  if (name && name !== "localhost" && name !== "127.0.0.1") {
    headers["strict-transport-security"] = "max-age=63072000; includeSubDomains";
  }
  return headers;
}

const PUBLISHED_ORIGIN = "https://uphaar.apps.grok.bot";

function normalizedHost(value: string) {
  let host = value.trim().toLowerCase().replace(/^https?:\/\//, "").replace(/\/.*$/, "");
  if (host.startsWith("[")) {
    const end = host.indexOf("]");
    if (end !== -1) host = host.slice(0, end + 1);
    return host;
  }
  if (host.endsWith(":443") || host.endsWith(":80")) return host.slice(0, host.lastIndexOf(":"));
  return host;
}

function hostMatches(originHost: string, candidate: string | null | undefined) {
  if (!candidate) return false;
  return candidate.split(",").some((part) => normalizedHost(part) === originHost);
}

function isLoopbackOrPrivate(host: string) {
  const name = normalizedHost(host);
  if (name === "localhost" || name === "127.0.0.1" || name === "::1" || name === "[::1]" || name === "0.0.0.0") return true;
  if (name.endsWith(".local") || name.endsWith(".internal")) return true;
  const parts = name.split(".");
  if (parts.length !== 4 || parts.some((part) => !/^\d+$/.test(part))) return false;
  const [a, b] = parts.map(Number);
  if (a === 10 || a === 127) return true;
  if (a === 192 && b === 168) return true;
  return a === 172 && b >= 16 && b <= 31;
}

function hostList(values: Array<string | null | undefined>) {
  return values.flatMap((value) => (value ? value.split(",") : [])).map((part) => part.trim()).filter(Boolean);
}

/**
 * The browser's Origin is the page address. Behind the host, the app often sees
 * a private Host and a request URL on that private address. The published site
 * is still the same page. A public Host that names a different site is rejected,
 * even when a visitor also sends a matching forwarded host.
 */
export function allowedCorsOrigin(origin: string | null, directHosts: Array<string | null | undefined>) {
  if (!origin) return null;
  let url: URL;
  try {
    url = new URL(origin);
  } catch {
    return null;
  }
  if (url.protocol !== "http:" && url.protocol !== "https:") return null;
  const originHost = url.host.toLowerCase();
  const extra = process.env.APP_WEB_ORIGIN?.trim() || process.env.NEXT_PUBLIC_APP_WEB_URL?.trim();
  if (origin === PUBLISHED_ORIGIN || (extra && origin === extra)) return origin;
  const direct = hostList(directHosts);
  const publicDirect = direct.filter((host) => !isLoopbackOrPrivate(host));
  if (publicDirect.some((host) => hostMatches(originHost, host))) return origin;
  if (publicDirect.length > 0) return null;
  if (direct.some((host) => hostMatches(originHost, host))) return origin;
  return null;
}
