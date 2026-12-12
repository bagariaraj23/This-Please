import assert from "node:assert/strict";
import { DEV_FESTIVAL_COOKIE, LOOK_COOKIE, MODE_SCRIPT, lookChoice } from "./look";

assert.equal(lookChoice(undefined), "festive", "festive by default");
assert.equal(lookChoice(null), "festive");
assert.equal(lookChoice("classic"), "classic", "an explicit choice of classic is kept");
assert.equal(lookChoice("christmas"), "festive", "the old cookie value still means festive");
assert.equal(lookChoice("festive"), "festive");
assert.equal(lookChoice("nonsense"), "festive");
assert.equal(LOOK_COOKIE, "uphaar_look");
assert.equal(DEV_FESTIVAL_COOKIE, "uphaar_dev_festival");
// The pre-paint script only reads and sets a class; it makes no network call.
assert.ok(MODE_SCRIPT.includes("prefers-color-scheme") && !MODE_SCRIPT.includes("fetch"));

console.log("look checks passed");
