// The festival registry lives in festivals/festivals.json. The app bundles a copy as its offline fallback.
// Run this after editing the registry. A test fails if the copy is stale.
import { copyFileSync } from "node:fs";
copyFileSync(new URL("../festivals/festivals.json", import.meta.url), new URL("../mobile/assets/festivals.json", import.meta.url));
console.log("synced mobile/assets/festivals.json");
