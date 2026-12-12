import assert from "node:assert/strict";
import { festivalCss } from "./festival-css";
import { FESTIVALS } from "./festivals";

for (const f of FESTIVALS) {
  const css = festivalCss(f);
  assert.ok(css.startsWith(`html[data-look="${f.id}"]:not(.dark){`), `${f.id} light rule`);
  assert.ok(css.includes(`html.dark[data-look="${f.id}"]{`), `${f.id} dark rule`);
  // The festival's own colours are what ends up on the page.
  assert.ok(css.includes(`--primary:#${f.palette.light.primary};`));
  assert.ok(css.includes(`--primary:#${f.palette.dark.primary};`));
  assert.ok(css.includes(`--background:#${f.palette.light.scaffold};`));
  assert.ok(css.includes(`--background:#${f.palette.dark.scaffold};`));
  // Every token the components rely on is defined, in light and dark.
  for (const token of ["background", "foreground", "card", "primary", "primary-foreground", "muted", "muted-foreground", "border", "tint-sage", "on-sage", "tint-night", "on-night", "pine", "on-pine", "gold", "on-gold", "brand-tile", "glow-a", "glow-b"]) {
    assert.equal(css.split(`--${token}:`).length - 1, 2, `${f.id} defines --${token} for light and dark`);
  }
  assert.ok(!/[<>{}]\s*[<>]/.test(css) && !css.includes("</"), "nothing in it can close a <style> tag");
}
assert.throws(() => festivalCss({ ...FESTIVALS[0], id: 'x"]{} body{' }), /lowercase/);

console.log("festival css checks passed");
