import { Redis } from "@upstash/redis";

let client: Redis | undefined;

/**
 * Upstash Redis for the Uphaar database.
 * `UPSTASH_REDIS_REST_URL` and `UPSTASH_REDIS_REST_TOKEN` are what
 * `Redis.fromEnv()` reads. `REDIS_REST_URL` and `REDIS_REST_TOKEN` are the
 * same pair when those names are set on the published app instead.
 */
export function restCredentials(): { url: string; token: string } | null {
  const url = process.env.UPSTASH_REDIS_REST_URL?.trim() || process.env.REDIS_REST_URL?.trim() || "";
  const token =
    process.env.UPSTASH_REDIS_REST_TOKEN?.trim() || process.env.REDIS_REST_TOKEN?.trim() || "";
  if (!url || !token) return null;
  return { url, token };
}

export function redisConfigured(): boolean {
  return restCredentials() !== null;
}

export function getRedis(): Redis | null {
  if (client) return client;
  const creds = restCredentials();
  if (!creds) return null;
  try {
    client = new Redis({ url: creds.url, token: creds.token });
  } catch {
    return null;
  }
  return client;
}
