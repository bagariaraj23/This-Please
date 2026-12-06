import { lookup } from "node:dns/promises";
import { request as httpRequest } from "node:http";
import { request as httpsRequest } from "node:https";
import { isIP } from "node:net";
import { brotliDecompressSync, gunzipSync, inflateSync } from "node:zlib";
import { ValidationError } from "@/lib/errors";
import { safeHttpUrl } from "@/lib/security";

export type UnfurledProduct = {
  url: string;
  title: string;
  imageUrl: string;
  amountRupees: number | null;
  currency: string | null;
  merchant: string;
  partial: boolean;
  detail: string;
};

const BLOCKED_HOST = /^(localhost|.*\.localhost|.*\.local|.*\.internal|metadata\.google\.internal|metadata\.goog)$/i;

function expandIpv6(input: string): number[] | null {
  const value = input.toLowerCase();
  if (value.includes(".")) return null;
  const halves = value.split("::");
  if (halves.length > 2) return null;
  const parse = (part: string) => {
    if (!part) return [] as number[];
    return part.split(":").map((group) => (/^[0-9a-f]{1,4}$/.test(group) ? Number.parseInt(group, 16) : Number.NaN));
  };
  const left = parse(halves[0] ?? "");
  const right = halves.length === 2 ? parse(halves[1] ?? "") : [];
  if ([...left, ...right].some((group) => Number.isNaN(group))) return null;
  if (halves.length === 1) return left.length === 8 ? left : null;
  const missing = 8 - left.length - right.length;
  if (missing < 0) return null;
  return [...left, ...Array<number>(missing).fill(0), ...right];
}

function dottedQuad(value: string) {
  const parts = value.split(".").map((part) => Number(part));
  if (parts.length !== 4 || parts.some((part) => !Number.isInteger(part) || part < 0 || part > 255)) return null;
  return parts as [number, number, number, number];
}

function ipv4Text(hi: number, lo: number) {
  return `${hi >> 8}.${hi & 255}.${lo >> 8}.${lo & 255}`;
}

/** Eight groups, including a trailing dotted IPv4 written inside the IPv6 text. */
function ipv6Groups(ip: string): number[] | null {
  const bare = ip.replace(/^\[|\]$/g, "").toLowerCase();
  const dotted = bare.match(/^(.*:)(\d{1,3}(?:\.\d{1,3}){3})$/);
  if (!dotted) return expandIpv6(bare);
  const quad = dottedQuad(dotted[2] ?? "");
  if (!quad) return null;
  const pair = `${((quad[0] << 8) | quad[1]).toString(16)}:${((quad[2] << 8) | quad[3]).toString(16)}`;
  return expandIpv6(`${dotted[1]}${pair}`);
}

/** IPv4 carried inside an IPv6 address, including the hex form ::ffff:7f00:1. */
export function ipv4FromMapped(ip: string): string | null {
  const groups = ipv6Groups(ip);
  if (!groups) return null;
  const mapped = groups.slice(0, 5).every((group) => group === 0) && groups[5] === 0xffff;
  if (!mapped) return null;
  return ipv4Text(groups[6] ?? 0, groups[7] ?? 0);
}

function isPrivateIpv4(parts: [number, number, number, number]) {
  const [a, b] = parts;
  if (a === 0 || a === 10 || a === 127) return true;
  if (a === 169 && b === 254) return true;
  if (a === 172 && b >= 16 && b <= 31) return true;
  if (a === 192 && b === 168) return true;
  if (a === 100 && b >= 64 && b <= 127) return true;
  if (a >= 224) return true;
  return false;
}

/**
 * NAT64, 6to4, and Teredo are refused outright. IPv4-compatible and IPv4-translated
 * addresses are refused when the IPv4 address they carry is not public.
 */
function isTransitionAddress(groups: number[]) {
  const [g0, g1, g2, g3, g4, g5, g6, g7] = groups;
  const nat64 = g0 === 0x64 && g1 === 0xff9b && g2 === 0 && g3 === 0 && g4 === 0 && g5 === 0;
  const nat64Local = g0 === 0x64 && g1 === 0xff9b && g2 === 1;
  const sixToFour = g0 === 0x2002;
  const teredo = g0 === 0x2001 && g1 === 0;
  const compatible = g0 === 0 && g1 === 0 && g2 === 0 && g3 === 0 && g4 === 0 && g5 === 0 && (g6 !== 0 || g7 > 1);
  const translated = g0 === 0 && g1 === 0 && g2 === 0 && g3 === 0 && g4 === 0xffff && g5 === 0;
  if (nat64 || nat64Local || sixToFour || teredo) return true;
  if (compatible || translated) return isPrivateIpv4(dottedQuad(ipv4Text(g6 ?? 0, g7 ?? 0)) ?? [0, 0, 0, 0]);
  return false;
}

/** A dotted address, a mapped IPv6 address, or a single integer some browsers treat as IPv4. */
export function addressFromHost(host: string): string | null {
  const bare = host.replace(/^\[|\]$/g, "");
  const mapped = ipv4FromMapped(bare);
  if (mapped) return mapped;
  if (isIP(bare)) return bare;
  if (!/^\d+$/.test(bare)) return null;
  const value = Number(bare);
  if (!Number.isInteger(value) || value < 0 || value > 0xffffffff) return null;
  return [24, 16, 8, 0].map((shift) => (value >>> shift) & 255).join(".");
}

export function isPrivateAddress(ip: string): boolean {
  const bare = ip.replace(/^\[|\]$/g, "").toLowerCase();
  if (bare.includes(":")) {
    const groups = ipv6Groups(bare);
    if (!groups) return true;
    const g0 = groups[0] ?? 0;
    const g7 = groups[7] ?? 0;
    if (groups.every((group) => group === 0) || (groups.slice(0, 7).every((group) => group === 0) && g7 === 1)) return true;
    if ((g0 & 0xfe00) === 0xfc00 || (g0 & 0xffc0) === 0xfe80 || (g0 & 0xff00) === 0xff00) return true;
    if (isTransitionAddress(groups)) return true;
    const mapped = ipv4FromMapped(bare);
    const quad = mapped ? dottedQuad(mapped) : null;
    return quad ? isPrivateIpv4(quad) : false;
  }
  const quad = dottedQuad(bare);
  if (!quad) return true;
  return isPrivateIpv4(quad);
}

export async function assertPublicUrl(raw: string) {
  const resolved = await resolvePublicUrl(raw);
  return resolved.href;
}

/** The public address the name resolved to. Later requests connect to this address, not a second lookup. */
export async function resolvePublicUrl(raw: string) {
  const safe = safeHttpUrl(raw);
  if (!safe) throw new ValidationError("Links have to start with http:// or https://.");
  const url = new URL(safe);
  const host = url.hostname.replace(/^\[|\]$/g, "");
  if (BLOCKED_HOST.test(host)) throw new ValidationError("That link cannot be read.");
  const literal = addressFromHost(host);
  const addresses = literal ? [literal] : (await lookup(host, { all: true, verbatim: true })).map((row) => row.address);
  if (addresses.length === 0 || addresses.some(isPrivateAddress)) {
    throw new ValidationError("That link cannot be read.");
  }
  return { href: safe, address: addresses[0] };
}

/**
 * Node asks for every address (`all: true`) before it connects. Answering with a
 * single string makes the address come back undefined and the read fail.
 */
type PinnedLookupCallback = (err: NodeJS.ErrnoException | null, address: string | { address: string; family: number }[], family?: number) => void;

export function createPinnedLookup(address: string, family: 4 | 6) {
  return (hostname: string, options: { all?: boolean } | PinnedLookupCallback, callback?: PinnedLookupCallback) => {
    void hostname;
    const done: PinnedLookupCallback | undefined = typeof options === "function" ? options : callback;
    if (!done) return;
    if (typeof options === "object" && options.all) {
      done(null, [{ address, family }]);
      return;
    }
    done(null, address, family);
  };
}

/** GET a page or image. The connection uses the address already checked, so a later DNS answer cannot point it inward. */
export function pinnedGet(target: { href: string; address: string }, headers: Record<string, string>, maxBytes: number) {
  const url = new URL(target.href);
  const family = target.address.includes(":") ? 6 : 4;
  const transport = url.protocol === "https:" ? httpsRequest : httpRequest;
  return new Promise<{ status: number; headers: Headers; body: Uint8Array }>((resolve, reject) => {
    const req = transport(
      url,
      {
        method: "GET",
        headers,
        timeout: 8000,
        lookup: createPinnedLookup(target.address, family),
      },
      (res) => {
        const chunks: Buffer[] = [];
        let size = 0;
        res.on("data", (chunk: Buffer) => {
          size += chunk.length;
          if (size > maxBytes) {
            req.destroy();
            reject(new ValidationError("That page is too large to read."));
            return;
          }
          chunks.push(chunk);
        });
        res.on("end", () => {
          const out = new Headers();
          for (const [key, value] of Object.entries(res.headers)) {
            if (typeof value === "string") out.set(key, value);
            else if (Array.isArray(value) && value[0]) out.set(key, value[0]);
          }
          resolve({ status: res.statusCode ?? 0, headers: out, body: Buffer.concat(chunks) });
        });
      },
    );
    req.on("error", reject);
    req.on("timeout", () => {
      req.destroy();
      reject(new Error("timeout"));
    });
    req.end();
  });
}

function decodedPage(body: Uint8Array, encoding: string) {
  const raw = Buffer.from(body);
  const kind = encoding.toLowerCase();
  let bytes: Buffer = raw;
  try {
    if (kind.includes("br")) bytes = Buffer.from(brotliDecompressSync(raw));
    else if (kind.includes("gzip")) bytes = Buffer.from(gunzipSync(raw));
    else if (kind.includes("deflate")) bytes = Buffer.from(inflateSync(raw));
  } catch {
    bytes = raw;
  }
  if (bytes.length > 3_000_000) bytes = bytes.subarray(0, 3_000_000);
  return new TextDecoder().decode(bytes);
}

function decode(value: string) {
  return value
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&#(\d+);/g, (_, code: string) => String.fromCodePoint(Number(code)))
    .trim();
}

const MAX_TAG = 2048;

/** A tag, or a bounded skip when the page never closes it. Scanning stays linear. */
function readTag(html: string, start: number) {
  const limit = Math.min(html.length, start + MAX_TAG);
  const end = html.indexOf(">", start);
  if (end < 0 || end >= limit) return { raw: "", next: limit };
  return { raw: html.slice(start, end + 1), next: end + 1 };
}

function attr(tag: string, name: string) {
  const lower = tag.toLowerCase();
  const key = name.toLowerCase();
  let from = 0;
  while (from < lower.length) {
    const at = lower.indexOf(key, from);
    if (at < 0) return "";
    const before = at === 0 ? " " : lower[at - 1];
    from = at + key.length;
    if (before !== " " && before !== "\t" && before !== "\n" && before !== "\r" && before !== "/") continue;
    let cursor = from;
    while (cursor < tag.length && tag[cursor] === " ") cursor += 1;
    if (tag[cursor] !== "=") continue;
    cursor += 1;
    while (cursor < tag.length && tag[cursor] === " ") cursor += 1;
    const quote = tag[cursor];
    if (quote !== '"' && quote !== "'") continue;
    const end = tag.indexOf(quote, cursor + 1);
    if (end < 0) return "";
    return tag.slice(cursor + 1, end);
  }
  return "";
}

function meta(html: string, key: string) {
  const lower = html.toLowerCase();
  const wanted = key.toLowerCase();
  let cursor = 0;
  while (cursor < html.length) {
    const at = lower.indexOf("<meta", cursor);
    if (at < 0) return "";
    const tag = readTag(html, at);
    cursor = Math.max(tag.next, at + 1);
    if (!tag.raw) continue;
    const name = (attr(tag.raw, "property") || attr(tag.raw, "name")).toLowerCase();
    if (name !== wanted) continue;
    const content = attr(tag.raw, "content");
    if (content) return decode(content);
  }
  return "";
}

function pageTitle(html: string) {
  const lower = html.toLowerCase();
  const at = lower.indexOf("<title");
  if (at < 0) return "";
  const tag = readTag(html, at);
  if (!tag.raw) return "";
  const close = lower.indexOf("</title", tag.next);
  if (close < 0) return "";
  return decode(html.slice(tag.next, Math.min(close, tag.next + 300)));
}

function jsonLdBlocks(html: string) {
  const blocks: string[] = [];
  const lower = html.toLowerCase();
  let cursor = 0;
  while (blocks.length < 8 && cursor < html.length) {
    const at = lower.indexOf("<script", cursor);
    if (at < 0) break;
    const tag = readTag(html, at);
    cursor = Math.max(tag.next, at + 1);
    if (!tag.raw || attr(tag.raw, "type").toLowerCase() !== "application/ld+json") continue;
    const close = lower.indexOf("</script", cursor);
    if (close < 0) break;
    if (close - cursor <= 200_000) blocks.push(html.slice(cursor, close));
    cursor = close + 9;
  }
  return blocks;
}

function asRecord(value: unknown): Record<string, unknown> | null {
  return value && typeof value === "object" ? (value as Record<string, unknown>) : null;
}

function productNode(value: unknown): Record<string, unknown> | null {
  const record = asRecord(value);
  if (!record) return null;
  const type = record["@type"];
  const types = (Array.isArray(type) ? type : [type]).map((item) => String(item).toLowerCase());
  if (types.includes("product")) return record;
  const graph = record["@graph"];
  if (Array.isArray(graph)) {
    for (const child of graph) {
      const found = productNode(child);
      if (found) return found;
    }
  }
  return null;
}

function textOf(value: unknown): string {
  if (typeof value === "string") return value.trim();
  if (Array.isArray(value)) return textOf(value[0]);
  const record = asRecord(value);
  if (!record) return "";
  if (typeof record.url === "string") return record.url.trim();
  if (typeof record.name === "string") return record.name.trim();
  return "";
}

function offerOf(product: Record<string, unknown>) {
  const offers = product.offers;
  const offer = Array.isArray(offers) ? asRecord(offers[0]) : asRecord(offers);
  if (!offer) return { amount: "", currency: "" };
  const price = offer.price ?? offer.lowPrice;
  return {
    amount: typeof price === "number" ? String(price) : typeof price === "string" ? price : "",
    currency: typeof offer.priceCurrency === "string" ? offer.priceCurrency : "",
  };
}

export function rupeesFromPrice(raw: string, currency: string | null) {
  const normalized = raw.replace(/[₹,\s]/g, "").replace(/^rs\.?/i, "");
  const amount = Number(normalized);
  if (!Number.isFinite(amount) || amount <= 0 || amount > 1_000_000) return null;
  if (currency && currency.toUpperCase() !== "INR") return null;
  return Math.round(amount);
}

export function parseProductHtml(html: string, pageUrl: string): UnfurledProduct {
  let jsonTitle = "";
  let jsonImage = "";
  let jsonPrice = "";
  let jsonCurrency = "";
  let jsonBrand = "";
  for (const block of jsonLdBlocks(html)) {
    try {
      const product = productNode(JSON.parse(block));
      if (!product) continue;
      jsonTitle = textOf(product.name);
      jsonImage = textOf(product.image);
      const offer = offerOf(product);
      jsonPrice = offer.amount;
      jsonCurrency = offer.currency;
      jsonBrand = textOf(product.brand);
      break;
    } catch {
      continue;
    }
  }

  let image = jsonImage || meta(html, "og:image") || meta(html, "twitter:image");
  const currency = (jsonCurrency || meta(html, "product:price:currency") || meta(html, "og:price:currency") || "").toUpperCase() || null;
  let amountRupees = rupeesFromPrice(jsonPrice || meta(html, "product:price:amount") || meta(html, "og:price:amount"), currency);
  const host = new URL(pageUrl).hostname.replace(/^www\./, "");
  if (host.includes("amazon.") || host.startsWith("amzn.")) {
    if (!image) {
      const hires = html.match(/data-old-hires="(https:\/\/m\.media-amazon\.com\/images\/I\/[^"]+)"/);
      if (hires?.[1]) image = decode(hires[1]);
    }
    if (amountRupees == null) {
      const embedded = html.match(/"priceAmount"\s*:\s*(\d+(?:\.\d+)?)[\s\S]{0,180}?currencySymbol"\s*:\s*"₹"/);
      if (embedded?.[1]) amountRupees = rupeesFromPrice(embedded[1], "INR");
    }
  }
  const title = fitTitle(jsonTitle || meta(html, "og:title") || meta(html, "twitter:title") || pageTitle(html));
  const imageUrl = absoluteUrl(image, pageUrl).replace(/^http:\/\//, "https://");

  const knownShop = shopName(host);
  return {
    url: pageUrl,
    title,
    imageUrl,
    amountRupees,
    currency,
    merchant: (jsonBrand && jsonBrand.toLowerCase() !== host ? jsonBrand : knownShop || host).slice(0, 80),
    partial: false,
    detail: "",
  };
}

const SHOPS: { match: string; name: string; slug: RegExp }[] = [
  { match: "amazon.", name: "Amazon", slug: /^\/([^/]+)\/(?:dp|gp\/product)\//i },
  { match: "amzn.", name: "Amazon", slug: /^\/([^/]+)\/(?:dp|gp\/product)\//i },
  { match: "apple.com", name: "Apple", slug: /\/buy-[^/]+\/(.+)/i },
  { match: "flipkart.com", name: "Flipkart", slug: /^\/([^/]+)\/p\//i },
  { match: "blinkit.com", name: "Blinkit", slug: /^\/prn\/([^/]+)/i },
  { match: "zeptonow.com", name: "Zepto", slug: /^\/pn\/([^/]+)/i },
  { match: "zepto.com", name: "Zepto", slug: /^\/pn\/([^/]+)/i },
  { match: "bigbasket.com", name: "BigBasket", slug: /^\/pd\/\d+\/([^/]+)/i },
  { match: "jiomart.com", name: "JioMart", slug: /^\/p\/(?:[^/]+\/)?([^/]+)/i },
  { match: "swiggy.com", name: "Swiggy Instamart", slug: /\/instamart\/(?:item|p)\/([^/]+)/i },
  { match: "myntra.com", name: "Myntra", slug: /\/([^/]+)\/\d+\/?$/i },
  { match: "nykaa.com", name: "Nykaa", slug: /\/([^/]+)\/p\/\d+/i },
  { match: "ajio.com", name: "Ajio", slug: /^\/(?:p|shop)\/([^/]+)/i },
  { match: "meesho.com", name: "Meesho", slug: /^\/p\/([^/]+)/i },
  { match: "croma.com", name: "Croma", slug: /^\/p\/([^/]+)/i },
  { match: "reliancedigital.in", name: "Reliance Digital", slug: /^\/p\/([^/]+)/i },
  { match: "tatacliq.com", name: "Tata CLiQ", slug: /^\/p\/([^/]+)/i },
  { match: "decathlon.in", name: "Decathlon", slug: /^\/p\/([^/]+)/i },
  { match: "firstcry.com", name: "FirstCry", slug: /^\/p\/([^/]+)/i },
];

function hostMatches(host: string, match: string) {
  if (match.endsWith(".")) return host.includes(match);
  return host === match || host.endsWith(`.${match}`);
}

export function shopName(host: string) {
  const normalized = host.replace(/^www\./, "").toLowerCase();
  return SHOPS.find((shop) => hostMatches(normalized, shop.match))?.name ?? "";
}

function titleFromSlug(slug: string) {
  let words = "";
  try {
    words = decodeURIComponent(slug);
  } catch {
    words = slug;
  }
  words = words.replace(/\.(html?)$/i, "").replace(/[-_+]+/g, " ").replace(/\s+/g, " ").trim();
  if (words.length < 3 || /^\d+$/.test(words) || /^(dp|p|pd|prn|item)$/i.test(words)) return "";
  return words.replace(/\b([a-z])/g, (letter) => letter.toUpperCase()).slice(0, 80);
}

/** A pasted host/path becomes https, and Amazon's tracking query is dropped so the product path remains. */
export function normalizeProductLink(raw: string) {
  let trimmed = raw.trim();
  if (!trimmed) return "";
  if (!/^[a-z][a-z0-9+.-]*:/i.test(trimmed) && /^[\w.-]+\.[a-z]{2,}([/:?#]|$)/i.test(trimmed)) {
    trimmed = `https://${trimmed}`;
  }
  const safe = safeHttpUrl(trimmed);
  if (!safe) return trimmed;
  const url = new URL(safe);
  const host = url.hostname.replace(/^www\./, "").toLowerCase();
  if (host.includes("amazon.") || host.includes("amzn.")) {
    url.search = "";
    url.hash = "";
  }
  return url.toString();
}

export function fallbackProduct(raw: string): UnfurledProduct | null {
  const safe = safeHttpUrl(normalizeProductLink(raw));
  if (!safe) return null;
  const url = new URL(safe);
  const host = url.hostname.replace(/^www\./, "");
  const shop = SHOPS.find((item) => hostMatches(host.toLowerCase(), item.match));
  const merchant = shop?.name || host;
  const slug = shop ? url.pathname.match(shop.slug)?.[1] ?? "" : "";
  const title = slug.includes(".") ? "" : titleFromSlug(slug.replace(/\//g, "-"));
  if (!title) return null;
  return {
    url: safe,
    title,
    imageUrl: "",
    amountRupees: null,
    currency: null,
    merchant: merchant.slice(0, 80),
    partial: true,
    detail: `${merchant} didn't include a photo or a price. The link has the name, not the picture. Add a photo if you have one, type the price, and the link still opens the product.`,
  };
}

export function looksLikeBlockedPage(title: string, html: string) {
  const sample = `${title}\n${html.slice(0, 2500)}`.toLowerCase();
  return /captcha|robot check|access denied|just a moment|enable javascript|service unavailable|site maintenance|error page|too many requests|online shopping india|buy mobiles/.test(sample);
}

function cleanProductTitle(value: string) {
  return value
    .replace(/\s+/g, " ")
    .replace(/^\s*buy\s+/i, "")
    .replace(/\s+online at low prices in india\b.*/i, "")
    .replace(/\s+\|\s+.*$/, "")
    .replace(/\s+[–—-]\s+amazon(?:\.in)?\s*$/i, "")
    .trim();
}

function fitTitle(value: string) {
  const clean = cleanProductTitle(value);
  if (clean.length <= 80) return clean;
  const cut = clean.slice(0, 80);
  const space = cut.lastIndexOf(" ");
  return (space > 40 ? cut.slice(0, space) : cut).replace(/[,\-–—]\s*$/, "").trim();
}

function absoluteUrl(value: string, pageUrl: string) {
  if (!value) return "";
  try {
    return safeHttpUrl(new URL(value, pageUrl).toString()) ?? "";
  } catch {
    return "";
  }
}

async function readPage(url: string, hops = 0): Promise<{ url: string; html: string }> {
  if (hops > 3) throw new ValidationError("That product page redirected too many times.");
  const target = await resolvePublicUrl(url);
  try {
    const response = await pinnedGet(
      target,
      {
        accept: "text/html,application/xhtml+xml",
        "user-agent": "Mozilla/5.0 (compatible; UphaarLinkPreview/1.0)",
      },
      2_000_000,
    );
    if (response.status >= 300 && response.status < 400) {
      const location = response.headers.get("location");
      if (!location) throw new ValidationError("Could not read that product page.");
      return readPage(new URL(location, target.href).toString(), hops + 1);
    }
    if (response.status < 200 || response.status >= 300) throw new ValidationError("Could not read that product page.");
    const type = response.headers.get("content-type") ?? "";
    if (!type.includes("html") && !type.includes("xml")) {
      throw new ValidationError("That page does not look like a product listing. Type the name and price instead.");
    }
    const html = decodedPage(response.body, response.headers.get("content-encoding") ?? "");
    return { url: target.href, html };
  } catch (err) {
    if (err instanceof ValidationError) throw err;
    throw new ValidationError("Could not read that product page. Type the name and price instead.");
  }
}

export async function unfurlProduct(raw: string): Promise<UnfurledProduct> {
  const normalized = normalizeProductLink(raw);
  if (!safeHttpUrl(normalized)) throw new ValidationError("Links have to start with http:// or https://.");
  const hinted = fallbackProduct(normalized);
  try {
    const page = await readPage(normalized);
    const product = parseProductHtml(page.html, page.url);
    product.url = normalizeProductLink(page.url) || product.url;
    if (product.imageUrl) {
      try {
        product.imageUrl = await assertPublicUrl(product.imageUrl);
      } catch {
        product.imageUrl = "";
      }
    }
    const fromPage = fallbackProduct(page.url);
    if (!product.title || looksLikeBlockedPage(product.title, page.html)) {
      const named = hinted ?? fromPage;
      if (named) return { ...named, url: product.url || named.url };
      const shop = shopName(new URL(page.url).hostname) || "That shop";
      throw new ValidationError(`${shop} didn't send the product. Type the name and price. The link still opens it.`);
    }
    return product;
  } catch (err) {
    const links = err instanceof ValidationError && err.message.startsWith("Links have");
    if (hinted && !links) return hinted;
    if (links) throw err;
    const shop = shopName(new URL(normalized).hostname);
    if (shop === "Amazon") {
      throw new ValidationError("Amazon didn't send the product name for that link. Paste the full product page, or type the name and price. The link still opens it.");
    }
    if (err instanceof ValidationError) throw err;
    throw new ValidationError("Could not read that product page. Type the name and price instead.");
  }
}
