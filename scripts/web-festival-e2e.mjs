// The festival theming and the Event Planner on the website, in a real browser.
//
//   npm i --no-save playwright-core
//   CHROME_PATH=/path/to/chrome node scripts/web-festival-e2e.mjs [http://127.0.0.1:3847] [http://127.0.0.1:3850]
//
// The first address is a normal (production-mode) server, where visitors must NOT be able to change the
// festival. The optional second one runs with UPHAAR_DEV_TOOLS=1, to test the developer toggle.
// It signs up a few accounts per server, so restart them between runs to reset the signup limit.
import { chromium } from 'playwright-core';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const B = process.argv[2] || 'http://127.0.0.1:3847';
const D = process.argv[3] || '';
const registry = JSON.parse(readFileSync(new URL('../festivals/festivals.json', import.meta.url), 'utf8'));
const run = Math.random().toString(36).slice(2, 6);
const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
const problems = [];

async function ctx(base, opts = {}) {
  const c = await browser.newContext({ baseURL: base, viewport: { width: 1280, height: 900 }, ...opts });
  const page = await c.newPage();
  page.on('pageerror', (e) => problems.push(`pageerror: ${e.message}`));
  page.on('console', (m) => { if (m.type() === 'error' && !/favicon|Failed to load resource/.test(m.text())) problems.push(`console: ${m.text()}`); });
  return { c, page };
}
async function signup(c, name) {
  const r = await c.request.post('/api/auth/signup', { data: { displayName: name, email: `${name.toLowerCase()}${run}@example.com`, password: 'Santa-pass-12345' } });
  assert.ok(r.status() === 200 || r.status() === 201, await r.text());
}
const css = (page, v) => page.evaluate((name) => getComputedStyle(document.documentElement).getPropertyValue(name).trim().toLowerCase(), v);
const look = (page) => page.locator('html').getAttribute('data-look');
const soonLocal = (days) => { const d = new Date(Date.now() + days * 86400000); const p = (n) => String(n).padStart(2, '0'); return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T18:00`; };

// ================= a normal server: the festival in season, and nobody can override it
{
  const { c, page } = await ctx(B);
  const api = await (await c.request.get('/api/festival')).json();
  const active = api.active?.id ?? null;
  await page.goto('/events');
  assert.equal(await look(page), active ?? 'classic', 'the page is dressed for the festival the server names');
  const nav = page.getByTestId('festival-nav');
  await nav.waitFor();
  const label = (await nav.innerText()).trim();
  assert.ok(active ? label.includes(api.active.copy.tab) : label.includes('Events'), `the centre link follows the festival: ${label}`);
  // A visitor cannot change what everyone sees.
  const other = registry.festivals.find((f) => f.id !== active).id;
  const res = await page.goto(`/events?festival=${other}`);
  assert.equal(new URL(res.url()).searchParams.get('festival'), other, 'no redirect: the parameter is ignored');
  assert.equal(await look(page), active ?? 'classic', '?festival= does nothing without dev tools');
  assert.equal(await page.getByLabel('Preview a festival').count(), 0, 'no developer picker for visitors');
  if (active) {
    // The footer lets anyone choose the classic look, and remembers it.
    await page.getByRole('button', { name: 'Classic' }).click();
    assert.equal(await look(page), 'classic');
    await page.reload();
    assert.equal(await look(page), 'classic', 'the choice is remembered');
    await page.getByRole('button', { name: new RegExp(api.active.name) }).click();
    assert.equal(await look(page), active);
    // the festival's colours are on the page
    assert.equal(await css(page, '--primary'), `#${api.active.palette.light.primary.toLowerCase()}`, 'the festival palette is applied');
  }
  await c.close();
}

// ================= Event Planner, as a host and as a guest
const host = await ctx(B);
await signup(host.c, 'Hosty');
await host.page.goto('/events/new');
await host.page.getByRole('button', { name: /Wedding/ }).click();
await host.page.getByLabel('Event name').fill('Mira & Dev’s wedding');
await host.page.getByLabel('Starts').fill(soonLocal(14));
await host.page.getByLabel(/Where/).fill('Rose Garden, Jaipur');
await host.page.getByLabel(/About the event/).fill('Mehendi at noon. Please bring an umbrella for the sun.');
await host.page.getByLabel(/Capacity/).fill('3');
await host.page.getByLabel(/Dress code/).fill('Festive Indian');
await host.page.getByRole('button', { name: 'Create event' }).click();
await host.page.waitForURL(/\/e\/[A-Z0-9]{6}$/);
const code = host.page.url().split('/e/')[1];
await host.page.getByRole('heading', { name: 'Mira & Dev’s wedding' }).waitFor();
assert.ok(await host.page.getByText('Rose Garden, Jaipur').isVisible());
await host.page.getByText('1 going').first().waitFor();
await host.page.getByText('2 spots left').first().waitFor();

// A guest opens the link while signed out: a preview with link-preview tags, and no one's name.
{
  const { c, page } = await ctx(B);
  await page.goto(`/e/${code}`);
  await page.getByText('You are invited').waitFor();
  await page.getByRole('link', { name: 'Sign in to RSVP' }).waitFor();
  const og = await page.locator('meta[property="og:title"]').getAttribute('content');
  assert.ok(og.includes('Mira & Dev’s wedding'));
  const desc = await page.locator('meta[property="og:description"]').getAttribute('content');
  assert.ok(desc.includes('Rose Garden, Jaipur') && desc.includes('1 going'));
  assert.ok(!desc.includes('Hosty') || desc.includes('Hosty invites you'), 'only the host name, never guests');
  assert.equal(await page.getByTestId('checklist').count(), 0, 'no checklist for a stranger');
  const ics = await (await c.request.get(`/api/planner/${code}/calendar`)).text();
  assert.ok(ics.includes('BEGIN:VCALENDAR') && ics.includes('SUMMARY:Mira & Dev’s wedding') && ics.includes('LOCATION:Rose Garden\\, Jaipur'));
  await page.getByRole('link', { name: 'Sign in to RSVP' }).click();
  await page.waitForURL(/\/login\?next=%2Fe%2F/);
  await c.close();
}

// Two guests race for the last two spots; a plus-one that does not fit is refused.
const guests = [];
for (const n of ['Gia', 'Hari', 'Isha']) {
  const g = await ctx(B);
  await signup(g.c, n);
  await g.page.goto(`/e/${code}`);
  await g.page.getByTestId('rsvp').waitFor();
  guests.push(g);
}
await guests[0].page.getByLabel('Plus ones').selectOption('1');
await guests[0].page.getByRole('button', { name: 'I’m going' }).click();
await guests[0].page.getByText('You said going').waitFor();
await guests[1].page.getByRole('button', { name: 'I’m going' }).click();
await guests[1].page.getByText(/Only 0 spots|This event is full|full/).first().waitFor({ timeout: 6000 }).catch(() => {});
await guests[1].page.reload();
const stillFree = await guests[1].page.getByText('You said going').count();
assert.equal(stillFree, 0, 'the third person did not get a spot that was not there');
await guests[1].page.getByText(/This event is full/).waitFor();
await guests[1].page.getByRole('button', { name: 'Maybe' }).click();
await guests[1].page.getByText('You said maybe').waitFor();
await host.page.reload();
await host.page.getByText('2 going · 3 with guests').first().waitFor();
await host.page.getByText('0 spots left').first().waitFor();
// The guest list shows names, and plus-ones.
await guests[2].page.reload();
await guests[2].page.getByText('Gia +1').waitFor();

// The host's tools; guests do not get them.
await host.page.getByLabel('Time').fill('12:00 pm');
await host.page.getByLabel('What happens').fill('Mehendi');
await host.page.getByRole('button', { name: 'Add' }).first().click();
await host.page.getByText('Mehendi').waitFor();
await host.page.getByLabel('New task').fill('Confirm the band');
await host.page.getByRole('button', { name: 'Add' }).last().click();
await host.page.getByText('Confirm the band').waitFor();
await host.page.getByRole('checkbox', { name: 'Confirm the band' }).check();
await host.page.getByText('1 of 1 done').waitFor();
await guests[2].page.reload();
await guests[2].page.getByTestId('agenda').getByText('Mehendi').waitFor();
assert.equal(await guests[2].page.getByTestId('checklist').count(), 0, 'the checklist is the host’s alone');
assert.equal(await guests[2].page.getByText('Cancel this event').count(), 0);
assert.equal((await guests[2].c.request.patch(`/api/planner/${code}`, { data: { title: 'Hijack' }, headers: { origin: B } })).status(), 403);

// Host edits the event, privately hides the guest list, then cancels.
await host.page.getByRole('link', { name: 'Edit details' }).click();
await host.page.waitForURL(/\/edit$/);
await host.page.getByLabel(/Capacity/).fill('10');
await host.page.getByLabel(/Guests can see who is coming/).uncheck();
await host.page.getByRole('button', { name: 'Save changes' }).click();
await host.page.waitForURL(new RegExp(`/e/${code}$`));
await host.page.getByText('7 spots left').first().waitFor();
await guests[2].page.reload();
await guests[2].page.getByText(/keeps the guest list private/).waitFor();
await host.page.getByRole('button', { name: 'Cancel this event' }).click();
await host.page.getByRole('dialog').getByRole('button', { name: 'Cancel event' }).click();
await host.page.waitForURL(/\/events$/);
const gone = await guests[2].page.goto(`/e/${code}`);
await guests[2].page.getByText(/could not be found|404/i).first().waitFor();
for (const g of guests) await g.c.close();
await host.c.close();

// ================= the developer toggle, on a server with dev tools on
if (D) {
  const { c, page } = await ctx(D);
  await signup(c, 'Devy');
  for (const f of registry.festivals) {
    await page.goto(`/events?festival=${f.id}`);
    await page.waitForURL((u) => !u.searchParams.has('festival'), { timeout: 8000 });
    assert.equal(await look(page), f.id, `${f.id}: the page is dressed for it`);
    assert.equal(await css(page, '--primary'), `#${f.palette.light.primary.toLowerCase()}`, `${f.id}: light palette`);
    assert.equal(await css(page, '--background'), `#${f.palette.light.scaffold.toLowerCase()}`);
    const nav = (await page.getByTestId('festival-nav').innerText()).trim();
    assert.ok(nav.includes(f.copy.tab), `${f.id}: the centre link says ${f.copy.tab} (got ${nav})`);
    // decoration: snow for Christmas, drifting emoji for the rest
    assert.ok((await page.locator(f.effects.includes('snow') ? '.snow' : '.fx').count()) === 1, `${f.id}: decoration`);
    // dark mode swaps in the festival's dark palette
    await page.getByRole('button', { name: 'Dark' }).click();
    assert.equal(await css(page, '--primary'), `#${f.palette.dark.primary.toLowerCase()}`, `${f.id}: dark palette`);
    assert.equal(await css(page, '--background'), `#${f.palette.dark.scaffold.toLowerCase()}`);
    await page.getByRole('button', { name: 'Light' }).click();
    // the API agrees with the page, so the app and site always match
    const api = await (await c.request.get('/api/festival')).json();
    assert.equal(api.active.id, f.id);
    assert.equal(api.source, 'dev');
  }
  // The exchange hub speaks the festival's language, and its twist is on screen.
  await page.goto('/santa?festival=diwali');
  await page.waitForURL((u) => !u.searchParams.has('festival'));
  await page.getByText('Light up someone’s Diwali').first().waitFor();
  await page.getByRole('link', { name: 'Start a swap' }).click();
  await page.waitForURL(/\/santa\/new$/);
  await page.getByLabel('Event name').fill('Office Diwali');
  await page.getByRole('button', { name: 'Create event' }).click();
  await page.waitForURL(/\/s\/[A-Z0-9]{6}$/);
  await page.getByText('Diwali Gift Swap').first().waitFor();
  const progress = page.getByTestId('progress-row');
  await progress.waitFor();
  assert.ok((await progress.innerText()).includes('1 of 4 lit'), 'joining lights the first diya');
  await page.getByLabel('Your Diwali wish').fill('Kaju katli and quiet evenings');
  await page.getByRole('button', { name: 'Save' }).click();
  await page.getByText('2 of 4 lit').waitFor();
  // tap the card: emoji burst and a joke
  await page.getByTestId('santa-code').click();
  await page.locator('.burst').first().waitFor({ timeout: 3000 });
  assert.ok(await page.locator('.burst').count() >= 1, 'a tap bursts into emoji');
  assert.ok((await page.getByText(/Shubh Deepavali|Mithai count|diya is hot|Cleaning day/).count()) >= 1, 'and the card tells a Diwali joke');
  // dev picker: none means the Event Planner is front and centre
  await page.getByLabel('Preview a festival').selectOption('none');
  await page.waitForLoadState('load');
  await page.getByTestId('festival-nav').waitFor();
  assert.equal(await look(page), 'classic');
  assert.ok((await page.getByTestId('festival-nav').innerText()).includes('Events'));
  assert.equal(await page.locator('.fx, .snow').count(), 0, 'no decoration out of season');
  await page.getByLabel('Preview a festival').selectOption('auto');
  await page.waitForLoadState('load');
  await c.close();
}

await browser.close();
if (problems.length) { console.log('PROBLEMS:\n' + [...new Set(problems)].join('\n')); process.exitCode = 1; } else console.log('festival + planner e2e passed');
