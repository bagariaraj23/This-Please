import registryJson from "../../festivals/festivals.json";

/**
 * The festival registry and the rule that picks the festival in season. Pure and dependency free, so
 * it runs the same on the server and in the browser, and has a Dart twin in the app that must agree
 * (both are tested against festivals/test-vectors.json).
 */

export type Palette = {
  scaffold: string; card: string; surfaceTint: string; border: string; primary: string; onPrimary: string;
  primarySoft: string; ink: string; muted: string; deep: string; onDeep: string; deepAccent: string; sage: string; onSage: string;
};

export type Calendar =
  | { rule: "fixed"; month: number; day: number; before: number; after: number }
  | { rule: "nth-weekday"; month: number; weekday: number; nth: number; before: number; after: number }
  | { rule: "dates"; dates: string[]; before: number; after: number };

export type FestivalCopy = {
  event: string; tab: string; hubTitle: string; hubSubtitle: string; start: string; join: string;
  giver: string; recipient: string; clue: string; clues: string; reveal: string; giftBoxTitle: string;
  intentLabel: string; intentHint: string; intentPlaceholder: string; steps: string[];
  tapCaptions: string[]; prompts: string[]; adjectives: string[]; nouns: string[];
};

export type Festival = {
  id: string;
  name: string;
  emoji: string;
  calendar: Calendar;
  /** "painter:santa" is drawn in code; "emoji:X" is a glyph. */
  mark: string;
  effects: string[];
  mechanics: { intent?: boolean; teams?: boolean; diyas?: boolean; countdown?: boolean };
  particles: string[];
  copy: FestivalCopy;
  palette: { light: Palette; dark: Palette };
  teams?: string[];
};

export type PlannerKindDef = {
  id: string; label: string; emoji: string; tagline: string; hero: { bg: string; fg: string; accent: string };
};

export type Registry = {
  version: number;
  planner: { emoji: string; tab: string; name: string; hubTitle: string; hubSubtitle: string; start: string; join: string; kinds: PlannerKindDef[]; tapCaptions: string[] };
  festivals: Festival[];
};

export const registry = registryJson as unknown as Registry;
export const FESTIVALS: readonly Festival[] = registry.festivals;
export const PLANNER = registry.planner;

export function festivalById(id: string | null | undefined): Festival | null {
  return FESTIVALS.find((f) => f.id === id) ?? null;
}

const DAY = 86_400_000;
const utc = (y: number, m: number, d: number) => Date.UTC(y, m - 1, d);

/** The day number (UTC midnight, in ms) of a calendar date written YYYY-MM-DD. */
export function dayNumber(iso: string): number {
  const [y, m, d] = iso.split("-").map(Number);
  return utc(y, m, d);
}

/** The festival's own day in a given year, or null when the registry has no date for that year. */
export function peakDay(cal: Calendar, year: number): number | null {
  switch (cal.rule) {
    case "fixed":
      return utc(year, cal.month, cal.day);
    case "nth-weekday": {
      const first = new Date(utc(year, cal.month, 1)).getUTCDay();
      const offset = (cal.weekday - first + 7) % 7;
      return utc(year, cal.month, 1 + offset + (cal.nth - 1) * 7);
    }
    case "dates": {
      const hit = cal.dates.find((d) => d.startsWith(`${year}-`));
      return hit ? dayNumber(hit) : null;
    }
  }
}

/**
 * The festival in season on a date (YYYY-MM-DD), or null. A festival is in season from `before` days
 * ahead of its day until `after` days past it. When two seasons overlap, the one whose day is nearer
 * wins, and registry order breaks a tie.
 */
export function activeFestival(day: string, festivals: readonly Festival[] = FESTIVALS): Festival | null {
  const today = dayNumber(day);
  const year = new Date(today).getUTCFullYear();
  let best: { festival: Festival; distance: number } | null = null;
  for (const festival of festivals) {
    for (const y of [year - 1, year, year + 1]) {
      const peak = peakDay(festival.calendar, y);
      if (peak === null) continue;
      const { before, after } = festival.calendar;
      if (today < peak - before * DAY || today > peak + after * DAY) continue;
      const distance = Math.abs(today - peak);
      if (!best || distance < best.distance) best = { festival, distance };
    }
  }
  return best?.festival ?? null;
}

export type FestivalSource = "auto" | "env" | "dev";
export type Resolved = { festival: Festival | null; source: FestivalSource };

/**
 * What the app and site show. Precedence: a developer override (only where dev tools are on), then the
 * server setting UPHAAR_FESTIVAL, then the calendar. "none" forces the Event Planner, "auto" is the calendar.
 */
export function resolveFestival(input: { day: string; env?: string | null; dev?: string | null; devTools?: boolean }): Resolved {
  const pick = (value: string | null | undefined, source: FestivalSource): Resolved | null => {
    const v = (value ?? "").trim().toLowerCase();
    if (!v || v === "auto") return null;
    if (v === "none" || v === "planner") return { festival: null, source };
    const f = festivalById(v);
    return f ? { festival: f, source } : null;
  };
  if (input.devTools) {
    const dev = pick(input.dev, "dev");
    if (dev) return dev;
  }
  return pick(input.env, "env") ?? { festival: activeFestival(input.day), source: "auto" };
}

/** Today in India as YYYY-MM-DD. */
export function todayInIndia(now = Date.now()): string {
  return new Date(now + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

export { devToolsEnabled } from "@/lib/dev-tools";

/** Everything a client needs to draw the exchange screens for a festival, with no registry of its own. */
export function exchangeVariant(festival: Festival) {
  return {
    id: festival.id,
    name: festival.name,
    emoji: festival.emoji,
    mark: festival.mark,
    effects: festival.effects,
    mechanics: festival.mechanics,
    particles: festival.particles,
    teams: festival.teams ?? [],
    copy: {
      event: festival.copy.event, tab: festival.copy.tab, hubTitle: festival.copy.hubTitle, hubSubtitle: festival.copy.hubSubtitle,
      start: festival.copy.start, join: festival.copy.join, giver: festival.copy.giver, recipient: festival.copy.recipient,
      clue: festival.copy.clue, clues: festival.copy.clues, reveal: festival.copy.reveal, giftBoxTitle: festival.copy.giftBoxTitle,
      intentLabel: festival.copy.intentLabel, intentHint: festival.copy.intentHint, intentPlaceholder: festival.copy.intentPlaceholder,
      steps: festival.copy.steps, tapCaptions: festival.copy.tapCaptions, prompts: festival.copy.prompts,
    },
  };
}
export type ExchangeVariant = ReturnType<typeof exchangeVariant>;
