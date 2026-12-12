import { cache } from "react";
import { headers } from "next/headers";
import { clientAddress, rateLimit } from "@/lib/rate-limit";

/**
 * One rate-limited look at an event code per page load. Join codes are short, so the page and its
 * link-preview tags share the same limit the API has: otherwise the page would be a way to try codes
 * without limit. Signed-in people are limited by account, everyone else by address.
 * `cache` makes the page and generateMetadata count as one look.
 */
export const santaLookupAllowed = cache(async (userId: string | null) => {
  const address = clientAddress(new Request("http://uphaar.local", { headers: await headers() })) ?? "unknown";
  return userId
    ? rateLimit(`santa-view:${userId}`, 120, 60 * 1000)
    : rateLimit(`santa-preview:${address}`, 60, 60 * 1000);
});

/** The same limit for event-planner links, so an event code cannot be tried in bulk either. */
export const plannerLookupAllowed = cache(async (userId: string | null) => {
  const address = clientAddress(new Request("http://uphaar.local", { headers: await headers() })) ?? "unknown";
  return userId
    ? rateLimit(`planner-view:${userId}`, 120, 60 * 1000)
    : rateLimit(`planner-preview:${address}`, 60, 60 * 1000);
});
