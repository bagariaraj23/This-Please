// Secret Santa on the website, in a real browser: create, a stranger's invite preview (with link-preview
// tags), sign-in that keeps the link, join, draw, gift box, clues, guess, reveal, and the look/mode controls.
//
//   npm i --no-save playwright-core
//   CHROME_PATH=/path/to/chrome node scripts/web-santa-e2e.mjs [http://127.0.0.1:3847]
//
// It signs up 5 accounts, so restart a local server between runs to reset the signup limit.
import { chromium } from 'playwright-core';
import assert from 'node:assert/strict';

const B = process.argv[2] || 'http://127.0.0.1:3847';
const run = Math.random().toString(36).slice(2, 6);
const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
const problems = [];

async function ctxFor(name) {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, baseURL: B });
  const page = await ctx.newPage();
  page.on('pageerror', (e) => problems.push(`${name} pageerror: ${e.message}`));
  page.on('console', (m) => { if (m.type() === 'error' && !/favicon|Failed to load resource/.test(m.text())) problems.push(`${name} console: ${m.text()}`); });
  return { ctx, page };
}
async function signup(ctx, name) {
  const r = await ctx.request.post('/api/auth/signup', { data: { displayName: name, email: `${name.toLowerCase()}${run}@example.com`, password: 'Santa-pass-12345' } });
  assert.ok(r.status() === 200 || r.status() === 201, await r.text());
  return (await r.json()).user.handle;
}

// Organizer (Asha) creates through the UI.
const asha = await ctxFor('asha');
await signup(asha.ctx, 'Asha');
await asha.page.goto('/santa');
await asha.page.getByText('Draw names. Keep it secret.').waitFor();
await asha.page.getByRole('link', { name: 'Start an event' }).click();
await asha.page.waitForURL('**/santa/new');
await asha.page.getByLabel('Event name').fill('Web Office Santa');
await asha.page.getByLabel(/Budget/).fill('500');
await asha.page.getByLabel('Exchange date, optional').fill('2026-12-24');
await asha.page.getByRole('button', { name: 'Create event' }).click();
await asha.page.waitForURL(/\/s\/[A-Z0-9]{6}$/);
const code = asha.page.url().split('/s/')[1];
console.log('created', code);
await asha.page.getByTestId('santa-code').waitFor({ timeout: 6000 });
assert.equal((await asha.page.getByTestId('santa-code').innerText()).trim(), code);
await asha.page.getByText('Budget ₹500').waitFor({ timeout: 6000 });

// Draw is blocked with one person.
assert.ok(await asha.page.getByRole('button', { name: 'Draw names' }).isDisabled());
await asha.page.getByText(/need 2 more people/).waitFor({ timeout: 6000 });

// Three friends open the shared link while signed out: they see the preview, with the right tags for link unfurling.
const friends = {};
for (const n of ['Ravi', 'Meera', 'Karan']) {
  const f = await ctxFor(n);
  const res = await f.page.goto(`/s/${code}`);
  assert.equal(res.status(), 200);
  await f.page.getByText('You are invited').waitFor({ timeout: 6000 });
  await f.page.getByText(/Asha is organizing a Secret Santa/).waitFor({ timeout: 6000 });
  await f.page.getByRole('link', { name: 'Sign in to join' }).waitFor({ timeout: 6000 });
  const og = await f.page.locator('meta[property="og:title"]').getAttribute('content');
  assert.equal(og, 'Join Asha’s Secret Santa');
  const desc = await f.page.locator('meta[property="og:description"]').getAttribute('content');
  assert.ok(desc.includes('Web Office Santa'));
  assert.ok(!desc.includes('Ravi'), 'no member names in the preview');
  // Following the sign-in link keeps the destination.
  await f.page.getByRole('link', { name: 'Sign in to join' }).click();
  await f.page.waitForURL(/\/login\?next=%2Fs%2F/);
  friends[n] = { ...f, handle: await signup(f.ctx, n) };
  await f.page.goto(`/s/${code}`);
  await f.page.getByRole('button', { name: 'Join the event' }).waitFor({ timeout: 6000 });
  await f.page.getByRole('button', { name: 'Join the event' }).click();
  await f.page.getByText('Who is in').waitFor();
  await f.page.getByText(`${n} (you)`).waitFor({ timeout: 6000 });
}
// Nobody else sees the join code panel being the organizer's controls.
assert.equal(await friends.Ravi.page.getByRole('button', { name: 'Draw names' }).count(), 0);

// Organizer sees everyone, then draws.
await asha.page.reload();
await asha.page.getByText('Who is in · 4').waitFor({ timeout: 6000 });
await asha.page.getByRole('button', { name: 'Draw names' }).click();
await asha.page.getByRole('dialog').getByRole('button', { name: 'Draw names' }).click();
await asha.page.getByText('Your giftee is waiting').waitFor();
console.log('drawn');

// Every person opens their gift box, and meets exactly one giftee.
const all = { Asha: asha, ...friends };
const gifteeOf = {};
for (const [n, c] of Object.entries(all)) {
  await c.page.reload();
  await c.page.getByText('Your giftee is waiting').waitFor();
  await c.page.getByRole('button', { name: 'Open your gift' }).click();
  await c.page.getByTestId('giftee-card').waitFor({ timeout: 6000 });
  const text = await c.page.getByTestId('giftee-card').innerText();
  gifteeOf[n] = ['Asha', 'Ravi', 'Meera', 'Karan'].find((x) => x !== n && text.includes(x));
  assert.ok(gifteeOf[n], `${n} has a giftee`);
  await c.page.getByText('Only you can see this.').waitFor({ timeout: 6000 });
  // reload: the gift stays opened
  await c.page.reload();
  await c.page.getByTestId('giftee-card').waitFor({ timeout: 6000 });
}
assert.equal(new Set(Object.values(gifteeOf)).size, 4, 'everyone is someone’s giftee');
const santaOf = Object.fromEntries(Object.entries(gifteeOf).map(([s, g]) => [g, s]));

// A clue goes from a Santa to the giftee, signed with a codename only.
const sender = santaOf.Ravi;
await all[sender].page.getByRole('button', { name: 'I know your coffee order' }).click();
await all[sender].page.getByRole('button', { name: 'Send clue' }).click();
await all[sender].page.getByText('✓ I know your coffee order').waitFor();
await all.Ravi.page.reload();
await all.Ravi.page.getByText('Clues from your Santa').waitFor();
const clueBlock = await all.Ravi.page.locator('.clue').first().innerText();
assert.ok(clueBlock.includes('I know your coffee order'));
assert.ok(!clueBlock.includes(sender), 'the clue does not name the Santa');

// One guess; the right one.
await all.Ravi.page.getByLabel('I think it is').selectOption({ label: sender });
await all.Ravi.page.getByRole('button', { name: 'Lock in my guess' }).click();
await all.Ravi.page.getByRole('dialog').getByRole('button', { name: 'Lock it in' }).click();
await all.Ravi.page.getByText(`You guessed ${sender}`).waitFor();

// Only the organizer sees Reveal Day. Then everyone sees the chain.
assert.equal(await friends.Meera.page.getByText('Reveal all Santas').count(), 0);
await asha.page.reload();
await asha.page.getByRole('button', { name: 'Reveal all Santas' }).click();
await asha.page.getByRole('dialog').getByRole('button', { name: 'Reveal' }).click();
await asha.page.getByText('Who gave to whom').waitFor();
await all.Ravi.page.reload();
await all.Ravi.page.getByTestId('santa-revealed').waitFor();
assert.ok((await all.Ravi.page.getByTestId('santa-revealed').innerText()).includes(sender));
await all.Ravi.page.getByText('You guessed it!').waitFor({ timeout: 6000 });
await all.Ravi.page.getByText(/Sharp guessers: Ravi/).waitFor({ timeout: 6000 });
assert.equal(await all.Ravi.page.locator('li:has-text("→")').count(), 4);


// "Open in the Uphaar app": an Android intent link with the website as the fallback, the app's own address on
// iOS, and nothing on a desktop browser.
{
  const agents = {
    android: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36',
    ios: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1',
  };
  for (const [name, userAgent] of Object.entries(agents)) {
    const c = await browser.newContext({ baseURL: B, userAgent });
    const page = await c.newPage();
    await page.goto(`/s/${code}`);
    const link = page.getByRole('link', { name: 'Open in the Uphaar app' });
    await link.waitFor({ timeout: 6000 });
    const href = await link.getAttribute('href');
    if (name === 'android') {
      assert.ok(href.startsWith(`intent://open/s/${code}#Intent;scheme=uphaar;package=app.uphaar.uphaar;`), href);
      assert.ok(href.includes(`S.browser_fallback_url=${encodeURIComponent(`${B}/s/${code}`)}`), 'falls back to the website');
    } else {
      assert.equal(href, `uphaar://open/s/${code}`);
    }
    await c.close();
  }
  const desktop = await browser.newContext({ baseURL: B });
  const dp = await desktop.newPage();
  await dp.goto(`/s/${code}`);
  await dp.getByText('You are invited').or(dp.getByText('Who is in')).first().waitFor();
  assert.equal(await dp.getByRole('link', { name: 'Open in the Uphaar app' }).count(), 0, 'no app button on a desktop browser');
  await desktop.close();

  // Verified-link files exist and are valid JSON, empty until the signing details are configured.
  const al = await (await fetch(`${B}/.well-known/assetlinks.json`)).json();
  assert.ok(Array.isArray(al));
  const aasa = await (await fetch(`${B}/.well-known/apple-app-site-association`)).json();
  assert.ok(aasa.applinks);
}


// Sign-in must not send anyone off this site, even with a crafted ?next= (a backslash reads as a slash).
for (const evil of ['/\\evil.example/phish', '//evil.example', '/%5Cevil.example', 'https://evil.example/']) {
  const c = await browser.newContext({ baseURL: B });
  const page = await c.newPage();
  await page.goto(`/login?next=${encodeURIComponent(evil)}`);
  await page.getByLabel(/Email/).fill(`ravi${run}@example.com`);
  await page.getByLabel('Password').fill('Santa-pass-12345');
  await page.getByRole('button', { name: /^Sign in$/ }).click();
  await page.waitForURL((url) => url.pathname === '/home', { timeout: 8000 });
  assert.equal(new URL(page.url()).origin, new URL(B).origin, `stayed on the site for next=${evil}`);
  await c.close();
}
// ...while a real invite link is still honoured.
{
  const c = await browser.newContext({ baseURL: B });
  const page = await c.newPage();
  await page.goto(`/login?next=${encodeURIComponent(`/s/${code}`)}`);
  await page.getByLabel(/Email/).fill(`ravi${run}@example.com`);
  await page.getByLabel('Password').fill('Santa-pass-12345');
  await page.getByRole('button', { name: /^Sign in$/ }).click();
  await page.waitForURL(`**/s/${code}`, { timeout: 8000 });
  await c.close();
}

// Link-preview tags and the page itself are rate limited per address, so codes cannot be tried in bulk.
{
  const noisy = await browser.newContext({ baseURL: B, extraHTTPHeaders: { 'x-forwarded-for': '203.0.113.77' } });
  let tagsAfter = null;
  for (let i = 0; i < 75; i += 1) {
    const html = await (await noisy.request.get(`/s/${code}`)).text();
    if (i === 74) tagsAfter = html;
  }
  assert.ok(!tagsAfter.includes('og:title'), 'no event details once an address is over the limit');
  assert.ok(!tagsAfter.includes('Web Office Santa'), 'the event name is not leaked to a limited address');
  await noisy.close();
}

// Look and mode controls.
const html = asha.page.locator('html');
await asha.page.goto('/santa');
await asha.page.getByRole('button', { name: 'Classic' }).click();
assert.equal(await html.getAttribute('data-look'), 'classic');
await asha.page.getByRole('button', { name: 'Christmas' }).click();
assert.equal(await html.getAttribute('data-look'), 'christmas');
await asha.page.getByRole('button', { name: 'Dark' }).click();
assert.ok((await html.getAttribute('class') ?? '').includes('dark'));
await asha.page.reload();
assert.ok((await html.getAttribute('class') ?? '').includes('dark'), 'dark is remembered');
assert.equal(await html.getAttribute('data-look'), 'christmas', 'look is remembered');
await asha.page.getByRole('button', { name: 'Light' }).click();
assert.ok(!((await html.getAttribute('class')) ?? '').includes('dark'));

for (const c of Object.values(all)) await c.ctx.close();
await browser.close();
if (problems.length) { console.log('PROBLEMS:\n' + problems.join('\n')); process.exitCode = 1; } else console.log('web e2e passed');
