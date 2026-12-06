import assert from "node:assert/strict";
import { rateLimit } from "./rate-limit";
import { getRedis, redisConfigured } from "./redis";

const previous = {
  UPSTASH_REDIS_REST_URL: process.env.UPSTASH_REDIS_REST_URL,
  UPSTASH_REDIS_REST_TOKEN: process.env.UPSTASH_REDIS_REST_TOKEN,
  REDIS_REST_URL: process.env.REDIS_REST_URL,
  REDIS_REST_TOKEN: process.env.REDIS_REST_TOKEN,
};

function setEnv(name: keyof typeof previous, value: string | undefined) {
  if (value === undefined) delete process.env[name];
  else process.env[name] = value;
}

async function main() {
  for (const name of Object.keys(previous) as (keyof typeof previous)[]) setEnv(name, undefined);
  assert.equal(redisConfigured(), false);
  assert.equal(getRedis(), null);

  setEnv("REDIS_REST_URL", "https://example.upstash.io");
  setEnv("REDIS_REST_TOKEN", "token");
  assert.equal(redisConfigured(), true);

  setEnv("UPSTASH_REDIS_REST_URL", "redis://example.upstash.io");
  setEnv("UPSTASH_REDIS_REST_TOKEN", "token");
  assert.equal(getRedis(), null);
  assert.equal(await rateLimit("sign-in", 5, 60_000), true);

  setEnv("UPSTASH_REDIS_REST_URL", "https://uphaar.upstash.io");
  setEnv("UPSTASH_REDIS_REST_TOKEN", "upstash-token");
  assert.equal(redisConfigured(), true);
  const redis = getRedis();
  assert.ok(redis);

  for (const name of Object.keys(previous) as (keyof typeof previous)[]) setEnv(name, previous[name]);
  console.log("redis client checks passed");
}

void main();
