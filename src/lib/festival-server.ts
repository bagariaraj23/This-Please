import { cache } from "react";
import { cookies } from "next/headers";
import { devToolsEnabled } from "@/lib/dev-tools";
import { resolveFestival, todayInIndia, type Festival, type FestivalSource } from "@/lib/festivals";
import { DEV_FESTIVAL_COOKIE, LOOK_COOKIE, lookChoice, type LookChoice } from "@/lib/look";

export type FestivalState = {
  /** The festival in season (or forced by a developer), or null: then the Event Planner is front and centre. */
  festival: Festival | null;
  source: FestivalSource;
  choice: LookChoice;
  /** What goes in <html data-look>: the festival's id when dressed for it, otherwise "classic". */
  look: string;
  devTools: boolean;
};

/** One resolution per request, shared by the layout, the header and the pages. */
export const getFestivalState = cache(async (): Promise<FestivalState> => {
  const jar = await cookies();
  const devTools = devToolsEnabled();
  const resolved = resolveFestival({
    day: todayInIndia(),
    env: process.env.UPHAAR_FESTIVAL,
    dev: jar.get(DEV_FESTIVAL_COOKIE)?.value,
    devTools,
  });
  const choice = lookChoice(jar.get(LOOK_COOKIE)?.value);
  return { festival: resolved.festival, source: resolved.source, choice, look: resolved.festival && choice === "festive" ? resolved.festival.id : "classic", devTools };
});
