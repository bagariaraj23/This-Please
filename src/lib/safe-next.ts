/**
 * A same-site path to return to after signing in. Safe for browser and server code.
 * Anything that could leave this site falls back to the default:
 * - "//host" and "/\host" (browsers read a backslash as a slash),
 * - tabs, newlines and other control characters the URL parser silently deletes,
 * - their encoded forms.
 */
export function safeNext(value: string | null | undefined, fallback = "/home"): string {
  if (!value || value.length > 1024) return fallback;
  if (!value.startsWith("/") || value.startsWith("//")) return fallback;
  if (/[\u0000- \u007F\\]/.test(value)) return fallback;
  if (/%(?:09|0a|0d|00|5c)/i.test(value)) return fallback;
  try {
    const base = "https://uphaar.invalid";
    const dest = new URL(value, base);
    if (dest.origin !== base) return fallback;
    const path = `${dest.pathname}${dest.search}${dest.hash}`;
    // Decoding must not reveal a second slash or a backslash at the start.
    const decoded = decodeURIComponent(dest.pathname);
    if (decoded.startsWith("//") || decoded.startsWith("/\\") || decoded.includes("\\")) return fallback;
    return path || fallback;
  } catch {
    return fallback;
  }
}
