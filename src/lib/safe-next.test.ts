import assert from "node:assert/strict";
import { safeNext } from "./safe-next";
import { safeNextPath } from "./security";

// Our own paths, including the Secret Santa link and its query, pass through.
for (const ok of ["/home", "/s/K7M2QX", "/santa/new", "/o/some-list?claim=abc", "/u/asha#top", "/people?q=ravi%20shah"]) {
  assert.equal(safeNext(ok), ok, ok);
}

// Everything that can leave the site falls back.
const evil = [
  "https://evil.example/s/x",
  "http://evil.example",
  "//evil.example",
  "///evil.example",
  "/\\evil.example", // browsers read the backslash as a slash
  "\\\\evil.example",
  "/\\/evil.example",
  "/\t/evil.example", // the URL parser deletes tabs and newlines
  "/\n/evil.example",
  "/\r/evil.example",
  "/ /evil.example",
  "/%09/evil.example",
  "/%0a/evil.example",
  "/%0D/evil.example",
  "/%00/evil.example",
  "/%5cevil.example",
  "/%5Cevil.example",
  "javascript:alert(1)",
  "data:text/html,<script>1</script>",
  "evil.example",
  "",
];
for (const bad of evil) assert.equal(safeNext(bad), "/home", JSON.stringify(bad));
assert.equal(safeNext(null), "/home");
assert.equal(safeNext(undefined), "/home");
assert.equal(safeNext("//evil.example", "/welcome"), "/welcome", "the fallback is honoured");
assert.equal(safeNext("/" + "a".repeat(2000)), "/home", "absurdly long values are refused");

// The server helper shares the same rules.
assert.equal(safeNextPath("/\\evil.example"), "/home");
assert.equal(safeNextPath("/s/K7M2QX"), "/s/K7M2QX");

console.log("safe next checks passed");
