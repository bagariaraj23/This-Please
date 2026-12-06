import assert from "node:assert/strict";
import { passwordError } from "./password-policy";
import { assertBrowserOrigin, hashToken, parseChipRupees, safeEqual, safeHttpUrl, safeNextPath } from "./security";

assert.equal(safeHttpUrl("javascript:alert(1)"), null);
assert.equal(safeHttpUrl("data:text/html,hi"), null);
assert.equal(safeHttpUrl("https://user:pass@shop.example/item"), null);
assert.equal(safeHttpUrl("https://shop.example/item"), "https://shop.example/item");
assert.equal(safeHttpUrl(""), null);

const refresh = "https://uphaar.test/api/auth/refresh";
assert.equal(safeNextPath("/home", refresh), "/home");
assert.equal(safeNextPath("/welcome?x=1", refresh), "/welcome?x=1");
assert.equal(safeNextPath("//evil.com", refresh), "/home");
assert.equal(safeNextPath("/\t/evil.com", refresh), "/home");
assert.equal(safeNextPath("/\r/evil.com", refresh), "/home");
assert.equal(safeNextPath("/%09/evil.com", refresh), "/home");
assert.equal(safeNextPath("/%0d/evil.com", refresh), "/home");

assert.equal(parseChipRupees(10), 1000);
assert.throws(() => parseChipRupees(9));
assert.throws(() => parseChipRupees(10.5));
assert.throws(() => parseChipRupees(500001));

assert.equal(safeEqual("abc", "abc"), true);
assert.equal(safeEqual("abc", "abd"), false);
assert.equal(safeEqual("abc", "abcd"), false);

assert.equal(hashToken("same").length, 64);
assert.notEqual(hashToken("a"), hashToken("b"));

assert.equal(passwordError("holiday1"), "Include an uppercase letter.");
assert.equal(passwordError("Uphaardemo1"), null);

assert.throws(() =>
  assertBrowserOrigin(
    new Request("http://127.0.0.1/api/auth/login", {
      method: "POST",
      headers: { cookie: "uphaar_access=abc", host: "127.0.0.1" },
    }),
  ),
);
assert.doesNotThrow(() =>
  assertBrowserOrigin(
    new Request("http://127.0.0.1/api/auth/login", {
      method: "POST",
      headers: { authorization: "Bearer abc", host: "127.0.0.1" },
    }),
  ),
);
assert.doesNotThrow(() =>
  assertBrowserOrigin(
    new Request("http://127.0.0.1/api/auth/login", {
      method: "POST",
      headers: { origin: "http://127.0.0.1", host: "127.0.0.1" },
    }),
  ),
);
assert.doesNotThrow(() =>
  assertBrowserOrigin(
    new Request("https://uphaar.apps.grok.bot/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://uphaar.apps.grok.bot",
        host: "uphaar.apps.grok.bot",
        "x-forwarded-host": "internal.proxy",
      },
    }),
  ),
);
assert.doesNotThrow(() =>
  assertBrowserOrigin(
    new Request("https://uphaar.apps.grok.bot/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://uphaar.apps.grok.bot",
        host: "uphaar.apps.grok.bot:443",
        "x-forwarded-host": "internal.proxy",
      },
    }),
  ),
);
assert.throws(() =>
  assertBrowserOrigin(
    new Request("https://uphaar.apps.grok.bot/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://evil.example",
        host: "uphaar.apps.grok.bot",
        "x-forwarded-host": "evil.example",
      },
    }),
  ),
);
assert.doesNotThrow(() =>
  assertBrowserOrigin(
    new Request("http://10.0.0.8:3000/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://uphaar.apps.grok.bot",
        host: "10.0.0.8:3000",
        "x-forwarded-host": "uphaar.apps.grok.bot:443",
      },
    }),
  ),
);
assert.throws(() =>
  assertBrowserOrigin(
    new Request("http://10.0.0.8:3000/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://evil.example",
        host: "10.0.0.8:3000",
        "x-forwarded-host": "evil.example",
      },
    }),
  ),
);
assert.throws(() =>
  assertBrowserOrigin(
    new Request("http://10.0.0.8:3000/api/auth/google", {
      method: "POST",
      headers: {
        origin: "https://preview.example",
        host: "10.0.0.8:3000",
        "x-forwarded-host": "preview.example",
      },
    }),
  ),
);

console.log("security checks passed");
