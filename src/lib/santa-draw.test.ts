import assert from "node:assert/strict";
import {
  SANTA_MAX,
  assignTeams,
  daysUntil,
  festivalPoints,
  stepsDone,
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

// Teams: even, random, never a team of one, and a name for everyone.
{
  const names = ["Red", "Blue", "Yellow", "Green"];
  for (const n of [2, 3, 4, 5, 8, 13, 30]) {
    const people = ids(n);
    const teams = assignTeams(people, names);
    assert.equal(teams.size, n, "everyone is on a team");
    const sizes = new Map<string, number>();
    for (const t of teams.values()) sizes.set(t, (sizes.get(t) ?? 0) + 1);
    const counts = [...sizes.values()];
    assert.ok(Math.max(...counts) - Math.min(...counts) <= 1, `${n} people split evenly: ${counts}`);
    if (n >= 4) assert.ok(Math.min(...counts) >= 2, "no one is alone on a team");
    assert.ok(sizes.size <= Math.min(4, Math.max(1, Math.floor(n / 2))));
  }
  assert.equal(assignTeams(ids(5), []).size, 0, "no teams, no assignments");
  assert.equal(assignTeams([], names).size, 0);
  const a = [...assignTeams(ids(8), names).entries()].map((e) => e.join(":")).sort().join();
  let varied = false;
  for (let i = 0; i < 20 && !varied; i++) varied = [...assignTeams(ids(8), names).entries()].map((e) => e.join(":")).sort().join() !== a;
  assert.ok(varied, "teams are random");
}

// Codenames come from the festival's own words, and stay unique.
{
  const pool = { adjectives: ["Sparkly", "Golden"], nouns: ["Diya", "Laddoo", "Rangoli"] };
  const names = makeCodenames(6, undefined, pool);
  assert.equal(new Set(names).size, 6);
  for (const n of names) assert.ok(/^(Sparkly|Golden) (Diya|Laddoo|Rangoli)$/.test(n), n);
  const many = makeCodenames(8, undefined, pool);
  assert.equal(new Set(many).size, 8, "falls back to numbered names when the pool runs out");
  assert.ok(many.some((n) => n.startsWith("Mystery Friend #")));
}

// Points and steps.
assert.equal(festivalPoints({ clues: 0, foundGiver: false }), 1);
assert.equal(festivalPoints({ clues: 3, foundGiver: false }), 4);
assert.equal(festivalPoints({ clues: 3, foundGiver: true }), 7);
assert.equal(festivalPoints({ clues: 50, foundGiver: true }), 1 + 6 + 3, "clues are capped");
assert.equal(festivalPoints({ clues: -4, foundGiver: false }), 1);
assert.deepEqual(stepsDone({ joined: true, hasIntent: false, clues: 0, guessed: false }), [true, false, false, false]);
assert.deepEqual(stepsDone({ joined: true, hasIntent: true, clues: 2, guessed: true }), [true, true, true, true]);

console.log("santa draw checks passed");
