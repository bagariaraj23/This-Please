import assert from "node:assert/strict";
import { appleAppSiteAssociation, assetLinks } from "./app-links";

const fp = Array.from({ length: 32 }, (_, i) => (i * 7 + 10).toString(16).toUpperCase().padStart(2, "0").slice(-2)).join(":");

// Nothing configured: honest empty answers, never a half-valid file.
assert.deepEqual(assetLinks({}), []);
assert.deepEqual(appleAppSiteAssociation({}), { applinks: { apps: [], details: [] } });

// A bad fingerprint is ignored; a good one is published for the app's package.
assert.deepEqual(assetLinks({ ANDROID_APP_SHA256_FINGERPRINTS: "not-a-fingerprint" }), []);
const links = assetLinks({ ANDROID_APP_SHA256_FINGERPRINTS: `${fp.toLowerCase()}, bad` });
assert.equal(links.length, 1);
assert.equal(links[0].target.package_name, "app.uphaar.uphaar");
assert.deepEqual(links[0].target.sha256_cert_fingerprints, [fp]);
assert.deepEqual(links[0].relation, ["delegate_permission/common.handle_all_urls"]);

// iOS needs a real Team ID.
assert.deepEqual(appleAppSiteAssociation({ APPLE_TEAM_ID: "short" }).applinks.details, []);
const aasa = appleAppSiteAssociation({ APPLE_TEAM_ID: "ABCDE12345" });
assert.equal(aasa.applinks.details[0].appIDs[0], "ABCDE12345.app.uphaar.uphaar");
assert.deepEqual(aasa.applinks.details[0].components, [{ "/": "/s/*" }, { "/": "/santa/*" }, { "/": "/e/*" }, { "/": "/events/*" }]);

console.log("app links checks passed");
