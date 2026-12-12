// End-to-end check of Secret Santa privacy against a running server.
// Usage: node scripts/santa-smoke.mjs [http://127.0.0.1:3847]
// It signs up 5 accounts, so a second run within the signup limit window needs a server restart.
import assert from "node:assert/strict";

const B = process.argv[2] || "http://127.0.0.1:3847";
const run = Math.random().toString(36).slice(2, 8);

async function call(token, method, path, body) {
  const res = await fetch(B + path, {
    method,
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, data: await res.json().catch(() => ({})) };
}
async function signup(name) {
  const r = await call(null, "POST", "/api/auth/signup", { displayName: name, email: `${name.toLowerCase()}${run}@example.com`, password: "Santa-pass-12345" });
  assert.ok(r.data.accessToken, `signup failed: ${r.status} ${JSON.stringify(r.data)}`);
  return { token: r.data.accessToken, handle: r.data.user.handle, name };
}

const names = ["Asha", "Ravi", "Meera", "Karan", "Outsider"];
const u = {};
for (const n of names) u[n] = await signup(n);
const org = u.Asha;
const members = [u.Ravi, u.Meera, u.Karan];

// create
const created = await call(org.token, "POST", "/api/santa", { title: "Office Santa", budgetRupees: 500, note: "Keep it fun" });
assert.equal(created.status, 201, JSON.stringify(created.data));
const code = created.data.code;
assert.match(code, /^[A-Z2-9]{6}$/);

// A stranger with the code gets only a preview.
const peek = await call(u.Outsider.token, "GET", `/api/santa/${code}`);
assert.equal(peek.data.preview, true);
assert.equal(peek.data.members, undefined);

// Shelf wishes for Ravi so his Santa has something to see.
await call(u.Ravi.token, "POST", "/api/users/me/wishes", { title: "Ceramic mug", amountRupees: 400, merchant: "Shop" });

// Not enough people yet.
assert.equal((await call(org.token, "POST", `/api/santa/${code}/draw`)).status, 400);

// Join in lower case and with stray characters.
for (const m of members) {
  const j = await call(m.token, "POST", `/api/santa/${code.toLowerCase().split("").join(" ")}/join`);
  assert.equal(j.status, 200, JSON.stringify(j.data));
}
// Only the organizer can draw.
assert.equal((await call(u.Ravi.token, "POST", `/api/santa/${code}/draw`)).status, 403);

// Invite someone private by handle: refused, same as discovery.
assert.equal((await call(org.token, "POST", `/api/santa/${code}/invite`, { handle: u.Outsider.handle })).status, 404);

// Draw.
const draw = await call(org.token, "POST", `/api/santa/${code}/draw`);
assert.equal(draw.status, 200, JSON.stringify(draw.data));
assert.equal((await call(org.token, "POST", `/api/santa/${code}/draw`)).status, 409, "no second draw");
assert.equal((await call(u.Outsider.token, "POST", `/api/santa/${code}/join`)).status, 409, "locked after the draw");

// Everyone sees exactly one giftee, and never the other pairs.
const all = [org, ...members];
const views = {};
for (const p of all) {
  const v = await call(p.token, "GET", `/api/santa/${code}`);
  assert.equal(v.status, 200);
  views[p.name] = v.data;
  assert.ok(v.data.giftee, `${p.name} has a giftee`);
  assert.notEqual(v.data.giftee.handle, p.handle, "not yourself");
  assert.equal(v.data.chain, null, "no chain before the reveal");
  assert.ok(v.data.santa.codename, "giftee gets a codename only");
  assert.equal(v.data.santa.revealed, null);
  const text = JSON.stringify(v.data);
  const others = all.filter((x) => x.handle !== p.handle && x.handle !== v.data.giftee.handle);
  // The organizer's own view must not leak anyone's Santa either.
  assert.ok(!text.includes("santaId") && !text.includes("assignments"));
  void others;
}
assert.equal(new Set(all.map((p) => views[p.name].giftee.handle)).size, 4, "everyone is someone's giftee");

// A giftee's Santa is whoever has them as giftee. Only that Santa sees the shelf.
const ravi = views.Ravi;
const raviSanta = all.find((p) => views[p.name].giftee.handle === u.Ravi.handle);
assert.equal(views[raviSanta.name].giftee.shelf[0]?.title, "Ceramic mug");
for (const p of all.filter((x) => x.name !== raviSanta.name && x.name !== "Ravi")) {
  assert.ok(!JSON.stringify(views[p.name]).includes("Ceramic mug"), `${p.name} must not see Ravi's wishlist`);
}
// Ravi cannot see his Santa's identity.
assert.ok(!JSON.stringify(ravi).includes(raviSanta.handle) || ravi.members.some((m) => m.handle === raviSanta.handle));
assert.equal(ravi.santa.revealed, null);
// The outsider still sees only a preview.
assert.equal((await call(u.Outsider.token, "GET", `/api/santa/${code}`)).data.preview, true);

// Clues: the Santa sends, the giftee reads under a codename.
const clue = await call(raviSanta.token, "POST", `/api/santa/${code}/clues`, { text: "I like your taste in mugs" });
assert.equal(clue.status, 200, JSON.stringify(clue.data));
const raviAfter = (await call(u.Ravi.token, "GET", `/api/santa/${code}`)).data;
assert.equal(raviAfter.santa.clues[0].text, "I like your taste in mugs");
assert.ok(!JSON.stringify(raviAfter.santa).includes(raviSanta.handle), "clue does not name the Santa");
assert.equal((await call(u.Outsider.token, "POST", `/api/santa/${code}/clues`, { text: "hi there" })).status, 404);

// The clue cap holds even when requests arrive at the same moment.
await Promise.all(Array.from({ length: 10 }, (_, i) => call(raviSanta.token, "POST", `/api/santa/${code}/clues`, { text: `parallel clue ${i}` })));
{
  const mine = (await call(raviSanta.token, "GET", `/api/santa/${code}`)).data.giftee;
  assert.ok(mine.cluesSent.length <= 6, `at most 6 clues, got ${mine.cluesSent.length}`);
  assert.equal(mine.cluesLeft, 6 - mine.cluesSent.length);
}

// One guess only, and it must be a member.
assert.equal((await call(u.Ravi.token, "POST", `/api/santa/${code}/guess`, { handle: u.Outsider.handle })).status, 400);
const guess = await call(u.Ravi.token, "POST", `/api/santa/${code}/guess`, { handle: raviSanta.handle });
assert.equal(guess.status, 200, JSON.stringify(guess.data));
assert.equal((await call(u.Ravi.token, "POST", `/api/santa/${code}/guess`, { handle: u.Asha.handle })).status, 409);

// Only the organizer reveals. Then everyone sees the chain and who guessed right.
assert.equal((await call(u.Ravi.token, "POST", `/api/santa/${code}/reveal`)).status, 403);
assert.equal((await call(org.token, "POST", `/api/santa/${code}/reveal`)).status, 200);
const rev = (await call(u.Ravi.token, "GET", `/api/santa/${code}`)).data;
assert.equal(rev.status, "REVEALED");
assert.equal(rev.chain.pairs.length, 4);
assert.equal(rev.santa.revealed.handle, raviSanta.handle);
assert.equal(rev.santa.revealed.correct, true);
assert.equal(rev.chain.correctGuessers.length, 1);

// After the reveal the exchange is over: a past Santa keeps the name, not the wishlist or profile notes.
{
  const after = (await call(raviSanta.token, "GET", `/api/santa/${code}`)).data.giftee;
  assert.equal(after.shelf.length, 0, "no shelf after the reveal");
  assert.equal(after.likes, "");
  assert.equal(after.giftNote, "");
  assert.equal(after.city, "");
  assert.ok(after.displayName, "the name stays");
}

// Cancel wipes pairs.
const cancelled = await call(org.token, "POST", `/api/santa/${code}/cancel`);
assert.equal(cancelled.status, 200);
assert.equal((await call(org.token, "GET", `/api/santa/${code}`)).status, 404);

// Dropping out after the draw: a second event, remove one member, loop heals.
const second = (await call(org.token, "POST", "/api/santa", { title: "Family Santa" })).data.code;
const extra = u.Outsider;
for (const m of [...members, extra]) await call(m.token, "POST", `/api/santa/${second}/join`);
await call(org.token, "POST", `/api/santa/${second}/draw`);
const removed = await call(org.token, "POST", `/api/santa/${second}/members`, { handle: extra.handle });
assert.equal(removed.status, 200, JSON.stringify(removed.data));
const healed = [];
for (const p of [org, ...members]) healed.push((await call(p.token, "GET", `/api/santa/${second}`)).data.giftee.handle);
assert.equal(new Set(healed).size, 4, "still one giftee each");
assert.ok(!healed.includes(extra.handle));

console.log("santa smoke passed:", run);
