/**
 * Verified app links. Android needs the SHA-256 fingerprint of the key that signs the app, and iOS needs
 * the Apple Team ID. Both are set per environment, never committed.
 *   ANDROID_APP_SHA256_FINGERPRINTS  comma separated, like AB:CD:...
 *   APPLE_TEAM_ID                    like ABCDE12345
 */
export const ANDROID_PACKAGE = "app.uphaar.uphaar";
export const IOS_BUNDLE_ID = "app.uphaar.uphaar";
export const LINK_PATHS = ["/s/*", "/santa/*", "/e/*", "/events/*"];

export function assetLinks(env: Record<string, string | undefined> = process.env) {
  const fingerprints = (env.ANDROID_APP_SHA256_FINGERPRINTS ?? "")
    .split(",")
    .map((f) => f.trim().toUpperCase())
    .filter((f) => /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(f));
  if (fingerprints.length === 0) return [];
  return [
    {
      relation: ["delegate_permission/common.handle_all_urls"],
      target: { namespace: "android_app", package_name: ANDROID_PACKAGE, sha256_cert_fingerprints: fingerprints },
    },
  ];
}

export function appleAppSiteAssociation(env: Record<string, string | undefined> = process.env) {
  const team = (env.APPLE_TEAM_ID ?? "").trim();
  if (!/^[A-Z0-9]{10}$/.test(team)) return { applinks: { apps: [], details: [] } };
  return {
    applinks: {
      apps: [],
      details: [{ appIDs: [`${team}.${IOS_BUNDLE_ID}`], components: LINK_PATHS.map((path) => ({ "/": path })) }],
    },
  };
}
