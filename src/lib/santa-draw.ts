import { randomInt } from "node:crypto";

/** Pure helpers for Secret Santa. No database access, so they are easy to test. */

export const SANTA_MIN = 3;
export const SANTA_MAX = 30;
export const SANTA_CLUE_CAP = 6;
export const SANTA_CLUE_MAX = 140;
export const SANTA_EVENT_CAP = 10;

export type Pair = { santaId: string; gifteeId: string };

type Rand = (maxExclusive: number) => number;

/** Fisher-Yates with a secure random source. Returns a new array. */
export function shuffle<T>(items: readonly T[], rand: Rand = (n) => randomInt(n)): T[] {
  const out = [...items];
  for (let i = out.length - 1; i > 0; i--) {
    const j = rand(i + 1);
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

/**
 * Everyone gives to one person and receives from one person, and nobody draws
 * themselves. A single shuffled loop (a -> b -> c -> a) guarantees all three.
 */
export function drawLoop(ids: readonly string[], rand?: Rand): Pair[] {
  const unique = [...new Set(ids)];
  if (unique.length < SANTA_MIN) throw new Error(`A draw needs at least ${SANTA_MIN} people.`);
  const order = shuffle(unique, rand);
  return order.map((santaId, i) => ({ santaId, gifteeId: order[(i + 1) % order.length] }));
}

/**
 * When someone leaves after the draw, their Santa takes over their giftee. The loop
 * stays whole: everyone still gives once and receives once.
 */
export function spliceOut(pairs: readonly Pair[], removedId: string): Pair[] {
  const gives = pairs.find((p) => p.santaId === removedId);
  const receives = pairs.find((p) => p.gifteeId === removedId);
  if (!gives || !receives) return pairs.map((p) => ({ ...p }));
  const rest = pairs.filter((p) => p.santaId !== removedId && p.gifteeId !== removedId);
  if (receives.santaId === gives.gifteeId) return rest; // a two-person loop collapses
  return [...rest, { santaId: receives.santaId, gifteeId: gives.gifteeId }];
}

const ADJECTIVES = [
  "Jolly", "Merry", "Cozy", "Sparkly", "Frosty", "Cheery", "Snowy", "Giggly", "Twinkly", "Toasty", "Plucky", "Dapper",
];
const ANIMALS = [
  "Reindeer", "Penguin", "Elf", "Snowman", "Polar Bear", "Gingerbread", "Owl", "Puffin", "Robin", "Yeti",
];

/** Unique playful codenames, so a giftee can follow clues without knowing who sent them. */
export function makeCodenames(
  count: number,
  rand?: Rand,
  pool: { adjectives: readonly string[]; nouns: readonly string[] } = { adjectives: ADJECTIVES, nouns: ANIMALS },
): string[] {
  const all: string[] = [];
  for (const a of pool.adjectives) for (const b of pool.nouns) all.push(`${a} ${b}`);
  const names = shuffle(all, rand);
  if (count <= names.length) return names.slice(0, count);
  const extra = Array.from({ length: count - names.length }, (_, i) => `Mystery Friend #${i + 1}`);
  return [...names, ...extra];
}

const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";

/** Short code people can read out or type. No 0/O/1/I/L. */
export function santaCode(rand: Rand = (n) => randomInt(n)): string {
  let out = "";
  for (let i = 0; i < 6; i++) out += CODE_ALPHABET[rand(CODE_ALPHABET.length)];
  return out;
}

export function normalizeSantaCode(input: string): string {
  return input.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 12);
}

/** Today in India as YYYY-MM-DD, for exchange dates. */
export function todayIst(now = Date.now()): string {
  return new Date(now + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

export function daysUntil(dateIso: string | null, now = Date.now()): number | null {
  if (!dateIso) return null;
  const a = Date.parse(`${todayIst(now)}T00:00:00Z`);
  const b = Date.parse(`${dateIso}T00:00:00Z`);
  return Math.round((b - a) / 86_400_000);
}

/**
 * Splits people into colour teams, as evenly as possible, in a random order. Never more teams than
 * half the people, so no team is a single person.
 */
export function assignTeams(ids: readonly string[], teamNames: readonly string[], rand?: Rand): Map<string, string> {
  const out = new Map<string, string>();
  if (teamNames.length === 0 || ids.length === 0) return out;
  const count = Math.max(1, Math.min(teamNames.length, Math.floor(ids.length / 2)));
  shuffle(ids, rand).forEach((id, i) => out.set(id, teamNames[i % count]));
  return out;
}

/** Festival points: 1 for joining, 1 per clue sent (up to the cap), and 3 for finding your giver. */
export function festivalPoints(input: { clues: number; foundGiver: boolean }): number {
  return 1 + Math.min(Math.max(0, input.clues), SANTA_CLUE_CAP) + (input.foundGiver ? 3 : 0);
}

/** The four steps a person can complete, in order. Used for the progress row (diyas, stars, hearts). */
export function stepsDone(input: { joined: boolean; hasIntent: boolean; clues: number; guessed: boolean }): boolean[] {
  return [input.joined, input.hasIntent, input.clues > 0, input.guessed];
}
