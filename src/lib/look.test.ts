import assert from "node:assert/strict";
import { isChristmasSeason, resolveLook } from "./look";

const at = (iso: string) => Date.parse(iso);

assert.equal(isChristmasSeason(at("2026-12-01T00:00:00+05:30")), true);
assert.equal(isChristmasSeason(at("2026-12-31T23:00:00+05:30")), true);
assert.equal(isChristmasSeason(at("2027-01-01T10:00:00+05:30")), true);
assert.equal(isChristmasSeason(at("2027-01-02T10:00:00+05:30")), false);
assert.equal(isChristmasSeason(at("2026-11-30T20:00:00+05:30")), false);
assert.equal(isChristmasSeason(at("2026-06-15T12:00:00+05:30")), false);
// India time decides the day: 19:00 UTC on 30 Nov is already 1 Dec in India.
assert.equal(isChristmasSeason(at("2026-11-30T19:00:00Z")), true);

assert.equal(resolveLook("classic", at("2026-12-12T00:00:00Z")), "classic", "a saved choice wins in December");
assert.equal(resolveLook("christmas", at("2026-06-12T00:00:00Z")), "christmas", "a saved choice wins in June");
assert.equal(resolveLook(undefined, at("2026-12-12T00:00:00Z")), "christmas");
assert.equal(resolveLook(undefined, at("2026-06-12T00:00:00Z")), "classic");
assert.equal(resolveLook("nonsense", at("2026-06-12T00:00:00Z")), "classic");

console.log("look checks passed");
