/**
 * Look and mode on the website.
 * - Look: "festive" (dress the site for the festival in season) or "classic". Festive is the default.
 * - Mode: Auto, Light or Dark, kept in this browser.
 */
export type LookChoice = "festive" | "classic";

export const LOOK_COOKIE = "uphaar_look";
/** A developer's festival override. Only honoured where dev tools are on. */
export const DEV_FESTIVAL_COOKIE = "uphaar_dev_festival";

/** Older builds saved "christmas" for the festive look; anything but an explicit "classic" is festive. */
export function lookChoice(saved: string | null | undefined): LookChoice {
  return saved === "classic" ? "classic" : "festive";
}

/** Runs before the page paints, so a dark phone never flashes light. It also marks the explicit choice. */
export const MODE_SCRIPT = `(function(){try{var d=document.documentElement,m=localStorage.getItem('uphaar_mode');if(m==='light'||m==='dark')d.dataset.mode=m;var dark=m==='dark'||(m!=='light'&&window.matchMedia('(prefers-color-scheme: dark)').matches);d.classList.toggle('dark',dark)}catch(e){}})();`;
