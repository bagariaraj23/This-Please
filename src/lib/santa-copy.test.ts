import assert from "node:assert/strict";
import { countdownText, inviteMessage, santaStatusLabel, shortDate } from "./santa-copy";

assert.equal(shortDate("2026-12-24"), "24 Dec 2026");
assert.equal(shortDate("garbage"), "garbage");
assert.equal(countdownText(null), null);
assert.equal(countdownText(-1), "Past");
assert.equal(countdownText(0), "Today");
assert.equal(countdownText(1), "Tomorrow");
assert.equal(countdownText(12), "12 days to go");
assert.equal(santaStatusLabel("OPEN"), "Open to join");
assert.equal(santaStatusLabel("DRAWN"), "Names drawn");
assert.equal(santaStatusLabel("REVEALED"), "Revealed");
const text = inviteMessage("Office Santa", "https://uphaar.apps.grok.bot/s/K7M2QX", "K7M2QX");
const diwali = inviteMessage("Office Diwali", "https://uphaar.apps.grok.bot/s/ABCDEF", "ABCDEF", "Diwali Gift Swap", "🪔", "Diwali");
assert.ok(diwali.includes("Diwali Gift Swap") && diwali.includes("🪔") && diwali.includes("tap the Diwali tab"));
assert.ok(text.includes("https://uphaar.apps.grok.bot/s/K7M2QX"), "the link is on its own line so WhatsApp makes it tappable");
assert.ok(text.includes("K7M2QX"));
console.log("santa copy checks passed");
