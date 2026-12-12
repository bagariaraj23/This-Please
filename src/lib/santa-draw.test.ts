import assert from "node:assert/strict";
import {
  SANTA_MAX,
  daysUntil,
  drawLoop,
  makeCodenames,
  normalizeSantaCode,
  santaCode,
  shuffle,
  spliceOut,
  todayIst,
  type Pair,
} from "./santa-draw";

const ids = (n: number) => Array.from({ length: n }, (_, i) => `u${i}`);

function assertValidDraw(people: string[], pairs: Pair[]) {
  assert.equal(pairs.length, people.length);
  assert.deepEqual(new Set(pairs.map((p) => p.santaId)), new Set(people), "everyone gives once");
  assert.deepEqual(new Set(pairs.map((p) => p.gifteeId)), new Set(people), "everyone receives once");
  for (const p of pairs) assert.notEqual(p.santaId, p.gifteeId, "nobody draws themselves");
}

// Every size from the minimum to the maximum, many times, always a valid draw.
for (let n = 3; n <= SANTA_MAX; n++) {
  for (let run = 0; run < 40; run++) assertValidDraw(ids(n), drawLoop(ids(n)));
}

// One single loop: following giftees from anyone visits everybody before returning.
{
  const pairs = drawLoop(ids(12));
  const next = new Map(pairs.map((p) => [p.santaId, p.gifteeId]));
  let at = "u0";
  const seen = new Set<string>();
  do {
    seen.add(at);
    at = next.get(at)!;
  } while (at !== "u0");
  assert.equal(seen.size, 12);
}

// Too few people, and duplicate ids do not count twice.
assert.throws(() => drawLoop(["a", "b"]));
assert.throws(() => drawLoop(["a", "a", "b"]));

// It is random, not a fixed order.
{
  const outcomes = new Set<string>();
  for (let i = 0; i < 60; i++) outcomes.add(drawLoop(ids(5)).map((p) => `${p.santaId}>${p.gifteeId}`).sort().join());
  assert.ok(outcomes.size > 10, "draws should vary");
}

// A seeded source makes the shuffle deterministic and a permutation.
{
  const rand = (n: number) => n - 1;
  assert.equal(shuffle([1, 2, 3, 4], rand).length, 4);
  assert.deepEqual([...shuffle([1, 2, 3, 4], rand)].sort(), [1, 2, 3, 4]);
}

// Someone leaves after the draw: the loop closes up and stays valid.
for (let n = 4; n <= 12; n++) {
  const people = ids(n);
  for (const gone of people) {
    const next = spliceOut(drawLoop(people), gone);
    assertValidDraw(people.filter((p) => p !== gone), next);
  }
}
{
  const pairs: Pair[] = [
    { santaId: "a", gifteeId: "b" },
    { santaId: "b", gifteeId: "c" },
    { santaId: "c", gifteeId: "a" },
  ];
  // b leaves: a (who gave to b) now gives to c (who b gave to).
  assert.deepEqual(spliceOut(pairs, "b").sort((x, y) => x.santaId.localeCompare(y.santaId)), [
    { santaId: "a", gifteeId: "c" },
    { santaId: "c", gifteeId: "a" },
  ]);
  assert.equal(spliceOut(pairs, "zzz").length, 3, "unknown person changes nothing");
}

// Codenames are unique and there are enough for a full event.
for (const n of [3, 30, 130]) {
  const names = makeCodenames(n);
  assert.equal(names.length, n);
  assert.equal(new Set(names).size, n);
}

// Join codes are short, readable, and forgiving to type.
for (let i = 0; i < 200; i++) assert.match(santaCode(), /^[A-HJKMNP-Z2-9]{6}$/);
assert.equal(normalizeSantaCode(" k7m-2qx "), "K7M2QX");
assert.equal(normalizeSantaCode("<script>"), "SCRIPT");

// Exchange date maths follows India time.
{
  const noonUtc = Date.parse("2026-12-24T12:00:00Z");
  assert.equal(todayIst(noonUtc), "2026-12-24");
  assert.equal(todayIst(Date.parse("2026-12-24T19:00:00Z")), "2026-12-25", "after 18:30 UTC it is already tomorrow in India");
  assert.equal(daysUntil("2026-12-25", noonUtc), 1);
  assert.equal(daysUntil("2026-12-24", noonUtc), 0);
  assert.equal(daysUntil("2026-12-20", noonUtc), -4);
  assert.equal(daysUntil(null, noonUtc), null);
}

console.log("santa draw checks passed");
