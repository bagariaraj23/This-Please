import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import {
  FESTIVALS, PLANNER, activeFestival, dayNumber, devToolsEnabled, exchangeVariant, festivalById, peakDay, resolveFestival, todayInIndia,
  type Festival, type Palette,
} from "./festivals";

// ---- the shared vectors: the app's Dart resolver is tested against the same file
const vectors = JSON.parse(readFileSync(new URL("../../festivals/test-vectors.json", import.meta.url), "utf8")) as { day: string; festival: string | null }[];
assert.ok(vectors.length >= 35);
for (const v of vectors) assert.equal(activeFestival(v.day)?.id ?? null, v.festival, v.day);

// ---- peak days
const fx = (id: string) => festivalById(id)!;
assert.equal(peakDay(fx("thanksgiving").calendar, 2026), dayNumber("2026-11-26"), "4th Thursday of November 2026");
assert.equal(peakDay(fx("thanksgiving").calendar, 2027), dayNumber("2027-11-25"));
assert.equal(peakDay(fx("friendshipday").calendar, 2026), dayNumber("2026-08-02"), "first Sunday of August 2026");
assert.equal(peakDay(fx("friendshipday").calendar, 2027), dayNumber("2027-08-01"));
assert.equal(peakDay(fx("valentines").calendar, 2027), dayNumber("2027-02-14"));
assert.equal(peakDay(fx("diwali").calendar, 2029), null, "no date listed for a year means the festival is simply not in season");
assert.equal(activeFestival("2029-11-05"), null);

// ---- overlap: the nearer festival day wins, registry order breaks a tie
const mk = (id: string, month: number, day: number, before: number, after: number): Festival => ({ ...FESTIVALS[0], id, calendar: { rule: "fixed", month, day, before, after } });
const near = mk("near", 6, 10, 10, 10), far = mk("far", 6, 20, 10, 10);
assert.equal(activeFestival("2026-06-14", [far, near])?.id, "near", "June 14 is 4 days from the 10th and 6 from the 20th");
assert.equal(activeFestival("2026-06-16", [near, far])?.id, "far");
assert.equal(activeFestival("2026-06-15", [far, near])?.id, "far", "a tie goes to the earlier in the list");

// ---- override precedence
const day = "2026-12-12";
assert.equal(resolveFestival({ day }).festival?.id, "christmas");
assert.equal(resolveFestival({ day }).source, "auto");
assert.equal(resolveFestival({ day, env: "diwali" }).festival?.id, "diwali");
assert.equal(resolveFestival({ day, env: "diwali" }).source, "env");
assert.equal(resolveFestival({ day, env: "none" }).festival, null, "none forces the Event Planner");
assert.equal(resolveFestival({ day, env: "auto" }).festival?.id, "christmas");
assert.equal(resolveFestival({ day, env: "no-such-festival" }).festival?.id, "christmas", "an unknown value is ignored");
assert.equal(resolveFestival({ day, env: "diwali", dev: "holi", devTools: true }).festival?.id, "holi", "a developer override beats the server setting");
assert.equal(resolveFestival({ day, env: "diwali", dev: "holi", devTools: true }).source, "dev");
assert.equal(resolveFestival({ day, env: "diwali", dev: "holi", devTools: false }).festival?.id, "diwali", "without dev tools a visitor cannot override");
assert.equal(resolveFestival({ day, dev: "holi", devTools: false }).festival?.id, "christmas");
assert.equal(resolveFestival({ day, dev: "NONE", devTools: true }).festival, null);
assert.equal(devToolsEnabled({ NODE_ENV: "production" }), false);
assert.equal(devToolsEnabled({ NODE_ENV: "production", UPHAAR_DEV_TOOLS: "1" }), true);
assert.equal(devToolsEnabled({ NODE_ENV: "development" }), true);
assert.equal(todayInIndia(Date.parse("2026-12-24T19:00:00Z")), "2026-12-25");

// ---- the registry itself is complete and consistent
assert.ok(FESTIVALS.length >= 8);
assert.equal(new Set(FESTIVALS.map((f) => f.id)).size, FESTIVALS.length, "ids are unique");
for (const f of FESTIVALS) {
  assert.match(f.id, /^[a-z]+$/);
  for (const k of ["event", "tab", "hubTitle", "hubSubtitle", "start", "join", "giver", "recipient", "clue", "clues", "reveal", "giftBoxTitle", "intentLabel", "intentHint", "intentPlaceholder"] as const) {
    assert.ok(f.copy[k] && f.copy[k].trim().length > 0, `${f.id}.copy.${k}`);
  }
  assert.equal(f.copy.steps.length, 4, `${f.id} has four steps`);
  assert.ok(f.copy.prompts.length >= 5, `${f.id} prompts`);
  assert.ok(f.copy.tapCaptions.length >= 3, `${f.id} captions`);
  assert.ok(f.copy.adjectives.length * f.copy.nouns.length >= 100, `${f.id} has room for 30 unique codenames`);
  assert.ok(f.particles.length >= 3);
  assert.match(f.mark, /^(painter:[a-z]+|emoji:.+)$/);
  if (f.mechanics.teams) assert.ok((f.teams ?? []).length >= 3, `${f.id} teams`);
  const c = f.calendar;
  assert.ok(c.before >= 0 && c.before <= 30 && c.after >= 0 && c.after <= 7, `${f.id} window`);
  if (c.rule === "dates") assert.ok(c.dates.length >= 3, `${f.id} has dates for the next few years`);
}
// Lunar festivals need dates for the current year, or they never appear.
const thisYear = new Date().getUTCFullYear();
for (const f of FESTIVALS) if (f.calendar.rule === "dates" && thisYear <= 2028) assert.ok(peakDay(f.calendar, thisYear) !== null, `${f.id} has a date for ${thisYear}`);

// ---- every palette is readable in light and dark (the app and the website both use these)
function lum(hex: string) {
  const c = [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}
const ratio = (a: string, b: string) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
const checks: [keyof Palette, keyof Palette, number][] = [
  ["ink", "scaffold", 7], ["ink", "card", 7], ["muted", "card", 4.5], ["muted", "scaffold", 4.5], ["muted", "surfaceTint", 4.5],
  ["onPrimary", "primary", 4.5], ["primary", "card", 3], ["primary", "scaffold", 3], ["onSage", "sage", 4.5], ["onDeep", "deep", 4.5],
  ["deepAccent", "deep", 4.5], ["ink", "primarySoft", 4.5], ["primary", "primarySoft", 3],
];
for (const f of FESTIVALS) for (const mode of ["light", "dark"] as const) {
  const p = f.palette[mode];
  for (const [a, b, need] of checks) assert.ok(ratio(p[a], p[b]) >= need, `${f.id} ${mode}: ${a} on ${b} is ${ratio(p[a], p[b]).toFixed(2)}, needs ${need}`);
  for (const [name, hex] of Object.entries(p)) assert.match(hex, /^[0-9A-Fa-f]{6}$/, `${f.id} ${mode} ${name}`);
  assert.ok(lum(p.scaffold) > 0.5 === (mode === "light"), `${f.id} ${mode} is really ${mode}`);
}
for (const k of PLANNER.kinds) {
  assert.ok(ratio(k.hero.bg.slice(1), k.hero.fg.slice(1)) >= 7, `${k.id} hero text`);
  assert.ok(ratio(k.hero.bg.slice(1), k.hero.accent.slice(1)) >= 4.5, `${k.id} hero accent`);
}
assert.deepEqual(PLANNER.kinds.map((k) => k.id), ["BIRTHDAY", "WEDDING", "ANNIVERSARY", "CORPORATE", "MEETUP", "TECH_EVENT", "FAMILY", "OTHER"]);

// ---- what a client gets for the exchange screens
const v = exchangeVariant(fx("holi"));
assert.equal(v.copy.giver, "Colour Buddy");
assert.deepEqual(v.teams.length, 4);
assert.equal((v as Record<string, unknown>).palette, undefined, "variants carry copy, not colours");

// ---- the Dart app ships a copy of the registry; it must be identical
const app = readFileSync(new URL("../../mobile/assets/festivals.json", import.meta.url), "utf8");
const source = readFileSync(new URL("../../festivals/festivals.json", import.meta.url), "utf8");
assert.equal(app, source, "mobile/assets/festivals.json is out of date. Run: node scripts/sync-festivals.mjs");

console.log("festival checks passed");
