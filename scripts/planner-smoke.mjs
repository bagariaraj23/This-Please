// End-to-end checks for the Event Planner, the festival exchange variants, idempotent creates and the
// festival endpoint, against a running server.
//   node scripts/planner-smoke.mjs [http://127.0.0.1:3847]
// It signs up 4 accounts, so restart a local server between runs to reset the signup limit.
import assert from "node:assert/strict";

const B = process.argv[2] || "http://127.0.0.1:3847";
const run = Math.random().toString(36).slice(2, 8);

async function call(token, method, path, body, headers = {}) {
  const res = await fetch(B + path, {
    method,
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}), ...headers },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let data = {};
  try { data = JSON.parse(text); } catch { data = { raw: text }; }
  return { status: res.status, data, headers: res.headers };
}
async function signup(name) {
  const r = await call(null, "POST", "/api/auth/signup", { displayName: name, email: `${name.toLowerCase()}${run}@example.com`, password: "Santa-pass-12345" });
  assert.ok(r.data.accessToken, `signup failed: ${r.status} ${JSON.stringify(r.data)}`);
  return { token: r.data.accessToken, handle: r.data.user.handle, name };
}
const soon = (days, hours = 18) => new Date(Date.now() + days * 86_400_000 + hours * 3_600_000).toISOString();

// ---------------- the festival endpoint
{
  const a = await call(null, "GET", "/api/festival");
  assert.equal(a.status, 200);
  assert.ok(["auto", "env"].includes(a.data.source));
  assert.ok(a.data.version >= 1 && a.data.day.match(/^\d{4}-\d{2}-\d{2}$/));
  const tag = a.headers.get("etag");
  assert.ok(tag, "has an ETag");
  if (!a.data.devTools) {
    assert.match(a.headers.get("cache-control"), /public.*max-age=300/, "shared answers are cacheable");
    const again = await fetch(B + "/api/festival", { headers: { "if-none-match": tag } });
    assert.equal(again.status, 304, "a repeat request is answered with 304");
    // Without dev tools nobody can override what everyone sees.
    const forced = await call(null, "GET", "/api/festival?festival=holi");
    assert.equal(forced.data.active?.id, a.data.active?.id, "?festival= is ignored in production");
    const cookie = await call(null, "GET", "/api/festival", undefined, { cookie: "uphaar_dev_festival=holi" });
    assert.equal(cookie.data.active?.id, a.data.active?.id, "the dev cookie is ignored in production");
    assert.equal(a.data.festivals, undefined, "no festival list for visitors");
  } else {
    const forced = await call(null, "GET", "/api/festival?festival=holi");
    assert.equal(forced.data.active.id, "holi");
    assert.equal(forced.data.source, "dev");
    assert.match(forced.headers.get("cache-control"), /no-store/, "a developer's override is never shared");
    assert.ok(forced.data.festivals.length >= 8);
  }
}

const names = ["Asha", "Ravi", "Meera", "Karan"];
const u = {};
for (const n of names) u[n] = await signup(n);
const org = u.Asha;
const guests = [u.Ravi, u.Meera, u.Karan];

// ---------------- Event Planner: create, safely retried
const body = { title: "Asha's 30th", kind: "BIRTHDAY", startsAt: soon(10), venue: "Terrace, Pune", description: "Bring snacks.", capacity: 3, dressCode: "Loud shirts" };
const key = `k-${run}-aaaaaaaa`;
const first = await call(org.token, "POST", "/api/planner", body, { "idempotency-key": key });
assert.equal(first.status, 201, JSON.stringify(first.data));
const code = first.data.code;
assert.match(code, /^[A-Z2-9]{6}$/);
const retry = await call(org.token, "POST", "/api/planner", body, { "idempotency-key": key });
assert.equal(retry.status, 201);
assert.equal(retry.data.code, code, "a retry returns the first answer");
assert.equal((await call(org.token, "GET", "/api/planner")).data.events.filter((e) => e.title === "Asha's 30th").length, 1, "and makes no second event");
assert.equal((await call(org.token, "POST", "/api/santa", { title: "Other thing" }, { "idempotency-key": key })).status, 422, "a key cannot be reused for a different request");
assert.equal((await call(org.token, "POST", "/api/planner", body, { "idempotency-key": "short" })).status, 400, "a malformed key is refused");

// The same key arriving five times at once creates exactly one event.
{
  const k = `p-${run}-bbbbbbbb`;
  const results = await Promise.all(Array.from({ length: 5 }, () => call(org.token, "POST", "/api/planner", { ...body, title: "Parallel party", capacity: null }, { "idempotency-key": k })));
  const ok = results.filter((r) => r.status === 201);
  assert.ok(ok.length >= 1 && new Set(ok.map((r) => r.data.code)).size === 1, "everyone who succeeded got the same event");
  assert.ok(results.every((r) => r.status === 201 || r.status === 409), "the rest were told to retry, not given a second event");
  const mine = (await call(org.token, "GET", "/api/planner")).data.events.filter((e) => e.title === "Parallel party");
  assert.equal(mine.length, 1, "exactly one event exists");
}

// ---------------- validation
assert.equal((await call(org.token, "POST", "/api/planner", { ...body, kind: "NOPE" })).status, 400);
assert.equal((await call(org.token, "POST", "/api/planner", { ...body, startsAt: soon(-30) })).status, 400, "not in the past");
assert.equal((await call(org.token, "POST", "/api/planner", { ...body, endsAt: soon(9) })).status, 400, "ends before it starts");
assert.equal((await call(org.token, "POST", "/api/planner", { ...body, giftListCode: "someone-elses-list" })).status, 400, "only your own gift list");
assert.equal((await call(null, "POST", "/api/planner", body)).status, 401);

// ---------------- RSVP: exact capacity under a race (capacity 3, the host is already going, so 2 spots)
const race = await Promise.all(guests.map((g) => call(g.token, "POST", `/api/planner/${code}/rsvp`, { status: "GOING", guests: 0 })));
assert.equal(race.filter((r) => r.status === 200).length, 2, "exactly two of three got a spot");
assert.equal(race.filter((r) => r.status === 409).length, 1, "the other was told it is full");
assert.match(race.find((r) => r.status === 409).data.error, /full|spot/i);
let view = (await call(org.token, "GET", `/api/planner/${code}`)).data;
assert.equal(view.counts.going, 3);
assert.equal(view.counts.headcount, 3);
assert.equal(view.counts.spotsLeft, 0);
// Repeating an RSVP changes nothing.
const goer = race.findIndex((r) => r.status === 200);
assert.equal((await call(guests[goer].token, "POST", `/api/planner/${code}/rsvp`, { status: "GOING" })).status, 200);
assert.equal((await call(org.token, "GET", `/api/planner/${code}`)).data.counts.headcount, 3, "an idempotent RSVP does not double count");
// Plus-ones count against capacity. Free a spot, then try to take it with a guest.
const loser = guests[race.findIndex((r) => r.status === 409)];
await call(guests[goer].token, "POST", `/api/planner/${code}/rsvp`, { status: "NO" });
const tooMany = await call(loser.token, "POST", `/api/planner/${code}/rsvp`, { status: "GOING", guests: 2 });
assert.equal(tooMany.status, 409, "a guest plus two friends does not fit in one spot");
assert.match(tooMany.data.error, /Only 1 spot is left/);
assert.equal((await call(loser.token, "POST", `/api/planner/${code}/rsvp`, { status: "GOING", guests: 0 })).status, 200);
assert.equal((await call(loser.token, "POST", `/api/planner/${code}/rsvp`, { status: "GOING", guests: 9 })).status, 400, "at most 5 guests");
// Capacity cannot be cut below who is already coming.
assert.equal((await call(org.token, "PATCH", `/api/planner/${code}`, { capacity: 1 })).status, 409);
assert.equal((await call(org.token, "PATCH", `/api/planner/${code}`, { capacity: 10 })).status, 200);

// ---------------- who can see and change what
assert.equal((await call(null, "GET", `/api/planner/${code}`)).status, 401);
assert.equal((await call(guests[0].token, "POST", `/api/planner/${code}/agenda`, { title: "Sneaky" })).status, 403, "guests cannot edit the agenda");
assert.equal((await call(guests[0].token, "PATCH", `/api/planner/${code}`, { title: "Hijacked" })).status, 403);
assert.equal((await call(guests[0].token, "POST", `/api/planner/${code}/cancel`)).status, 403);
const ag = await call(org.token, "POST", `/api/planner/${code}/agenda`, { at: "6:30 pm", title: "Cake", details: "Candles are a fire hazard" });
assert.equal(ag.status, 201);
await call(org.token, "POST", `/api/planner/${code}/agenda`, { at: "7:00 pm", title: "Dinner" });
const task = await call(org.token, "POST", `/api/planner/${code}/tasks`, { title: "Order the cake" });
assert.equal(task.status, 201);
await call(org.token, "PATCH", `/api/planner/${code}/tasks/${task.data.id}`, { done: true });
const guestView = (await call(guests[0].token, "GET", `/api/planner/${code}`)).data;
assert.equal(guestView.agenda.length, 2, "guests see the agenda");
assert.equal(guestView.agenda[0].title, "Cake", "in order");
assert.deepEqual(guestView.tasks, [], "the checklist is the organizer's alone");
assert.equal((await call(guests[0].token, "PATCH", `/api/planner/${code}/tasks/${task.data.id}`, { done: false })).status, 403);
const orgView = (await call(org.token, "GET", `/api/planner/${code}`)).data;
assert.equal(orgView.tasks.length, 1);
assert.equal(orgView.tasks[0].done, true);
// An id from another event cannot be touched.
const other = await call(org.token, "POST", "/api/planner", { ...body, title: "Second event", capacity: null });
assert.equal((await call(org.token, "DELETE", `/api/planner/${other.data.code}/agenda/${ag.data.id}`)).status, 404, "an agenda item belongs to one event");
assert.equal((await call(org.token, "DELETE", `/api/planner/${code}/agenda/${ag.data.id}`)).status, 200);
// Guest list privacy.
assert.ok(guestView.guests.length >= 2 && guestView.guests.every((g) => g.note === ""), "guests never see each other's notes");
await call(org.token, "PATCH", `/api/planner/${code}`, { showGuestList: false });
const hidden = (await call(guests[0].token, "GET", `/api/planner/${code}`)).data;
assert.equal(hidden.guests.length, 0);
assert.equal(hidden.guestListHidden, true);
assert.ok((await call(org.token, "GET", `/api/planner/${code}`)).data.guests.length >= 2, "the organizer still sees everyone");

// ---------------- calendar file
{
  const r = await fetch(`${B}/api/planner/${code}/calendar`);
  assert.equal(r.status, 200);
  assert.match(r.headers.get("content-type"), /text\/calendar/);
  const text = await r.text();
  assert.ok(text.startsWith("BEGIN:VCALENDAR") && text.includes("SUMMARY:Asha's 30th") && text.includes(`/e/${code}`));
  assert.equal((await fetch(`${B}/api/planner/ZZZZZZ/calendar`)).status, 404);
}

// ---------------- the list is paginated without gaps or repeats
{
  for (let i = 0; i < 3; i++) await call(org.token, "POST", "/api/planner", { ...body, title: `Page event ${i}`, startsAt: soon(20 + i), capacity: null });
  const p1 = (await call(org.token, "GET", "/api/planner?take=2")).data;
  assert.equal(p1.events.length, 2);
  assert.ok(p1.nextCursor, "there is more");
  const seen = new Set(p1.events.map((e) => e.code));
  let cursor = p1.nextCursor;
  let guard = 0;
  while (cursor && guard++ < 10) {
    const page = (await call(org.token, "GET", `/api/planner?take=2&cursor=${cursor}`)).data;
    for (const e of page.events) { assert.ok(!seen.has(e.code), "no repeats across pages"); seen.add(e.code); }
    cursor = page.nextCursor;
  }
  const all = (await call(org.token, "GET", "/api/planner?take=50")).data.events;
  assert.equal(seen.size, all.length, "paging visits every event exactly once");
  const times = all.map((e) => e.startsAt);
  assert.deepEqual(times, [...times].sort(), "soonest first");
}

// ---------------- cancel hides the event from everyone but the organizer
assert.equal((await call(org.token, "POST", `/api/planner/${other.data.code}/cancel`)).status, 200);
assert.equal((await call(guests[1].token, "GET", `/api/planner/${other.data.code}`)).status, 404);
assert.equal((await call(guests[1].token, "POST", `/api/planner/${other.data.code}/rsvp`, { status: "GOING" })).status, 404, "no RSVPs to a cancelled event");

// ---------------- festival exchanges: the same engine, each with its own words and twist
{
  const make = async (kind, title) => (await call(org.token, "POST", "/api/santa", { title, kind, budgetRupees: 300 })).data.code;
  const holi = await make("holi", "Office Holi");
  for (const g of guests) await call(g.token, "POST", `/api/santa/${holi}/join`);
  assert.equal((await call(org.token, "GET", `/api/santa/${holi}`)).data.variant.copy.giver, "Colour Buddy");
  assert.equal((await call(org.token, "POST", `/api/santa/${holi}/draw`)).status, 200);
  const views = {};
  for (const p of [org, ...guests]) views[p.name] = (await call(p.token, "GET", `/api/santa/${holi}`)).data;
  const teamNames = ["Gulaal Red", "Neel Blue", "Haldi Yellow", "Hara Green"];
  for (const v of Object.values(views)) {
    assert.ok(teamNames.includes(v.myTeam), `has a colour team: ${v.myTeam}`);
    assert.ok(v.members.every((m) => teamNames.includes(m.team)), "teams are open to the event");
    assert.match(v.santa.codename, /^(Rangeela|Splashy|Colourful|Bubbly|Messy|Vibrant|Cheery|Fizzy|Zesty|Playful|Peppy|Gulaal) /, "codenames use the festival's words");
    assert.equal(v.progress.steps.length, 4);
  }
  assert.equal(new Set(Object.values(views).map((v) => v.myTeam)).size, 2, "four people make two teams, never a team of one");
  // A personal note reaches only the giver.
  const setNote = await call(org.token, "POST", `/api/santa/${holi}/intent`, { text: "Teal, and a crate of kachori 7731" });
  assert.equal(setNote.status, 200);
  let giver = null;
  for (const g of guests) { const v = (await call(g.token, "GET", `/api/santa/${holi}`)).data; if (v.giftee.handle === org.handle) giver = { g, v }; }
  assert.equal(giver.v.giftee.intent, "Teal, and a crate of kachori 7731", "the giver sees it");
  for (const g of guests.filter((x) => x !== giver.g)) {
    const v = (await call(g.token, "GET", `/api/santa/${holi}`)).data;
    assert.ok(!JSON.stringify(v).includes("kachori 7731"), "nobody else sees the note");
  }
  assert.equal((await call(org.token, "GET", `/api/santa/${holi}`)).data.myIntent, "Teal, and a crate of kachori 7731");
  assert.equal((await call(u.Ravi.token, "POST", `/api/santa/${holi}/intent`, { text: "x".repeat(500) })).status, 200);
  assert.equal((await call(u.Ravi.token, "GET", `/api/santa/${holi}`)).data.myIntent.length, 140, "notes are cut to 140 characters");
  await call(giver.g.token, "POST", `/api/santa/${holi}/clues`, { text: "I have a pichkari" });
  assert.equal((await call(org.token, "POST", `/api/santa/${holi}/reveal`)).status, 200);
  const rev = (await call(org.token, "GET", `/api/santa/${holi}`)).data;
  assert.ok(rev.chain.scoreboard.length >= 1 && rev.chain.scoreboard[0].points >= rev.chain.scoreboard.at(-1).points, "a scoreboard, best first");
  assert.ok(rev.chain.teams.length === 2 && rev.chain.teams[0].points >= rev.chain.teams[1].points, "team totals, best first");
  const after = (await call(giver.g.token, "GET", `/api/santa/${holi}`)).data.giftee;
  assert.equal(after.intent, "", "the note is gone once the exchange is over");

  // Another festival: its own words, no teams.
  const ny = await make("newyear", "Office New Year");
  const nyv = (await call(org.token, "GET", `/api/santa/${ny}`)).data;
  assert.equal(nyv.variant.copy.giver, "Resolution Buddy");
  assert.equal(nyv.myTeam, "");
  // An unknown kind becomes the original.
  const odd = await make("not-a-festival", "Mystery");
  assert.equal((await call(org.token, "GET", `/api/santa/${odd}`)).data.kind, "christmas");
  // Existing events are unchanged: they stay Christmas.
  const diya = await make("diwali", "Office Diwali");
  for (const g of guests) await call(g.token, "POST", `/api/santa/${diya}/join`);
  await call(org.token, "POST", `/api/santa/${diya}/draw`);
  const dv = (await call(org.token, "GET", `/api/santa/${diya}`)).data;
  assert.ok(dv.community && dv.community.total === 16 && dv.community.lit >= 4, `the wall of diyas counts every step: ${JSON.stringify(dv.community)}`);
  assert.deepEqual(dv.progress.steps, ["Joined", "Shared a wish", "Sent a blessing", "Made a guess"]);
}

console.log("planner smoke passed:", run);
