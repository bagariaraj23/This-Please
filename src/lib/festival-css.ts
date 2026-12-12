import type { Festival, Palette } from "@/lib/festivals";

/**
 * The website's colours for one festival, written from the registry so the app and the site can never
 * drift apart. Light applies to the festival's look; dark applies when <html> also has .dark. The selectors
 * are specific enough to beat the base light and dark tokens, whatever order the style sheets load in.
 */
function tokens(p: Palette): string {
  const c = (hex: string) => `#${hex}`;
  const a = (hex: string, alpha: number) => `color-mix(in srgb, #${hex} ${Math.round(alpha * 100)}%, transparent)`;
  return [
    ["background", c(p.scaffold)], ["foreground", c(p.ink)], ["card", c(p.card)], ["card-foreground", c(p.ink)],
    ["popover", c(p.card)], ["popover-foreground", c(p.ink)], ["primary", c(p.primary)], ["primary-foreground", c(p.onPrimary)],
    ["secondary", c(p.surfaceTint)], ["secondary-foreground", c(p.ink)], ["muted", c(p.surfaceTint)], ["muted-foreground", c(p.muted)],
    ["accent", c(p.primarySoft)], ["accent-foreground", c(p.ink)], ["border", c(p.border)], ["input", c(p.border)], ["ring", c(p.primary)],
    ["glow-a", a(p.primarySoft, 0.6)], ["glow-b", a(p.sage, 0.55)],
    ["tint-warm", c(p.primarySoft)], ["tint-sage", c(p.sage)], ["on-sage", c(p.onSage)], ["tint-sage-strong", c(p.sage)], ["on-sage-strong", c(p.onSage)],
    ["tint-night", c(p.deep)], ["on-night", c(p.onDeep)], ["portrait-bg", c(p.surfaceTint)], ["thumb-bg", c(p.surfaceTint)],
    ["selected-title", c(p.muted)], ["ring-track", c(p.border)], ["ink-shadow", c(p.ink)], ["brand-tile", c(p.primary)],
    ["pine", c(p.deep)], ["on-pine", c(p.onDeep)], ["gold", c(p.deepAccent)], ["on-gold", c(p.deep)],
  ]
    .map(([k, v]) => `--${k}:${v};`)
    .join("");
}

export function festivalCss(f: Festival): string {
  if (!/^[a-z]+$/.test(f.id)) throw new Error("festival id must be lowercase letters");
  return `html[data-look="${f.id}"]:not(.dark){${tokens(f.palette.light)}}html.dark[data-look="${f.id}"]{${tokens(f.palette.dark)}}`;
}
