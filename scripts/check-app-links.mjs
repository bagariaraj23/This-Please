// Checks that a site vouches for the app, the way Android and iOS will check it.
//
//   node scripts/check-app-links.mjs [https://uphaar.apps.grok.bot] [AB:CD:...:EF]
//
// With a fingerprint as the second argument, it must be among those published. Exits non-zero on a problem.
const base = (process.argv[2] || "https://uphaar.apps.grok.bot").replace(/\/$/, "");
const want = (process.argv[3] || "").toUpperCase();
const PACKAGE = "app.uphaar.uphaar";
let failed = false;
const fail = (message) => { failed = true; console.log(`  ✗ ${message}`); };
const ok = (message) => console.log(`  ✓ ${message}`);

async function fetchJson(path) {
  // Neither Android nor iOS follows redirects for these files, so neither do we.
  const res = await fetch(base + path, { redirect: "manual" });
  console.log(`${path}  → HTTP ${res.status}`);
  if (res.status !== 200) { fail(`expected 200, got ${res.status}${res.status >= 300 && res.status < 400 ? " (redirects are not followed)" : ""}`); return null; }
  if (!base.startsWith("https://")) fail("must be served over https");
  const type = res.headers.get("content-type") || "";
  if (type.includes("json")) ok(`content-type ${type}`);
  else fail(`content-type should be JSON, got "${type}"`);
  try { return await res.json(); } catch { fail("body is not valid JSON"); return null; }
}

const android = await fetchJson("/.well-known/assetlinks.json");
if (android) {
  const statements = (Array.isArray(android) ? android : []).filter(
    (s) => s?.target?.namespace === "android_app" && s.target.package_name === PACKAGE && (s.relation || []).includes("delegate_permission/common.handle_all_urls"),
  );
  if (statements.length === 0) fail(`no statement for ${PACKAGE}. Set ANDROID_APP_SHA256_FINGERPRINTS on the published app.`);
  else {
    const prints = statements.flatMap((s) => s.target.sha256_cert_fingerprints || []);
    ok(`${PACKAGE} with ${prints.length} fingerprint(s)`);
    if (want) {
      if (prints.includes(want)) ok("your fingerprint is published");
      else fail(`fingerprint ${want} is not published`);
    }
  }
}

const apple = await fetchJson("/.well-known/apple-app-site-association");
if (apple) {
  const ids = (apple.applinks?.details || []).flatMap((d) => d.appIDs || []);
  if (ids.some((id) => id.endsWith(`.${PACKAGE}`))) ok(`iOS app ${ids.join(", ")}`);
  else fail("no iOS app listed. Set APPLE_TEAM_ID on the published app.");
}

console.log(failed ? "\nNot ready: links will open the browser or show an 'Open with' chooser." : "\nReady. After installing a build signed with that key, run: adb shell pm verify-app-links --re-verify " + PACKAGE);
process.exit(failed ? 1 : 0);
