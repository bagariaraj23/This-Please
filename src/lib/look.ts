/** The website's two looks. Christmas Cheer is the default in December until someone picks one. */
export type Look = "classic" | "christmas";

export const LOOK_COOKIE = "uphaar_look";

/** December through New Year's Day, in India. */
export function isChristmasSeason(now = Date.now()) {
  const ist = new Date(now + 5.5 * 60 * 60 * 1000);
  const month = ist.getUTCMonth() + 1;
  return month === 12 || (month === 1 && ist.getUTCDate() === 1);
}

export function resolveLook(saved: string | null | undefined, now = Date.now()): Look {
  if (saved === "classic" || saved === "christmas") return saved;
  return isChristmasSeason(now) ? "christmas" : "classic";
}

/** Runs before the page paints, so a dark phone never flashes light. It also marks the explicit choice. */
export const MODE_SCRIPT = `(function(){try{var d=document.documentElement,m=localStorage.getItem('uphaar_mode');if(m==='light'||m==='dark')d.dataset.mode=m;var dark=m==='dark'||(m!=='light'&&window.matchMedia('(prefers-color-scheme: dark)').matches);d.classList.toggle('dark',dark)}catch(e){}})();`;
