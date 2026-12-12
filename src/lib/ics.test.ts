import assert from "node:assert/strict";
import { buildIcs, icsDate, icsFold, icsText } from "./ics";

assert.equal(icsDate(new Date("2026-12-24T18:30:00Z")), "20261224T183000Z");
assert.equal(icsDate(new Date("2027-01-05T03:04:05Z")), "20270105T030405Z", "zero padded");

// Characters with meaning in the format are escaped.
assert.equal(icsText("a,b;c\\d\ne"), "a\\,b\;c\\\\d\\ne");
assert.equal(icsText("line1\r\nline2"), "line1\\nline2");

// Long lines fold at 75 bytes, never splitting a character, and unfold back to the original.
const long = "DESCRIPTION:" + "é".repeat(100);
const folded = icsFold(long);
for (const line of folded.split("\r\n")) assert.ok(new TextEncoder().encode(line).length <= 75, "a line is at most 75 bytes");
assert.equal(folded.split("\r\n").map((l, i) => (i === 0 ? l : l.slice(1))).join(""), long);
assert.equal(icsFold("short"), "short");

const ics = buildIcs({
  code: "K7M2QX",
  title: "Asha's 30th, finally",
  description: "Bring snacks; wear something loud.",
  venue: "Terrace, 12 MG Road, Pune",
  startsAt: new Date("2026-12-24T14:00:00Z"),
  endsAt: null,
  url: "https://uphaar.apps.grok.bot/e/K7M2QX",
  now: new Date("2026-12-12T00:00:00Z"),
});
const lines = ics.split("\r\n");
assert.equal(lines[0], "BEGIN:VCALENDAR");
assert.equal(lines[lines.length - 2], "END:VCALENDAR");
assert.equal(lines[lines.length - 1], "", "ends with a line break");
assert.ok(ics.includes("UID:K7M2QX@uphaar.apps.grok.bot"));
assert.ok(ics.includes("DTSTART:20261224T140000Z"));
assert.ok(ics.includes("DTEND:20261224T160000Z"), "no end time means two hours");
assert.ok(ics.includes("SUMMARY:Asha's 30th\\, finally"));
assert.ok(ics.includes("LOCATION:Terrace\\, 12 MG Road\\, Pune"));
assert.ok(ics.includes("Bring snacks\; wear something loud."));
assert.ok(ics.includes("https://uphaar.apps.grok.bot/e/K7M2QX"));
assert.ok(!ics.includes("\n\n"), "no blank lines");

// Nothing a guest types can start a new calendar line.
const evil = buildIcs({ code: "AAAAAA", title: "x\r\nEND:VEVENT\r\nBEGIN:VEVENT", description: "", venue: "", startsAt: new Date(0), endsAt: new Date(3600_000), url: "https://u/e/AAAAAA" });
assert.equal(evil.split("\r\n").filter((l) => l === "END:VEVENT").length, 1, "an injected END:VEVENT stays inside the text");
assert.ok(!evil.includes("LOCATION:"), "no venue, no location line");

console.log("ics checks passed");
