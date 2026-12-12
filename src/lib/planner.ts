import type { Prisma, PlannerKind, RsvpStatus } from "@prisma/client";
import { prisma } from "@/lib/prisma";
import type { PublicUser } from "@/lib/auth";
import { AuthorizationError, ConflictError, NotFoundError, ValidationError } from "@/lib/errors";
import { cleanText } from "@/lib/security";
import { normalizeSantaCode, santaCode } from "@/lib/santa-draw";
import { PLANNER } from "@/lib/festivals";

/**
 * The Event Planner: one event, a link to share, RSVPs, an agenda and a checklist.
 *
 * Consistency choices, in one place:
 * - An RSVP locks the event row for the length of its transaction, so two guests cannot both take the
 *   last spot. Capacity is exact, never "roughly".
 * - Lists load in two queries however many events there are: the page, then every count for that page.
 * - A guest list is only shown when the organizer allows it; checklists are the organizer's alone.
 */

export const PLANNER_EVENT_CAP = 30;
export const AGENDA_CAP = 40;
export const TASK_CAP = 60;
export const MAX_PLUS_ONES = 5;
export const MAX_CAPACITY = 100_000;
const KINDS = new Set(PLANNER.kinds.map((k) => k.id));
const DAY = 86_400_000;

const person = { handle: true, displayName: true, avatarType: true } as const;
const publicPerson = (u: { handle: string; displayName: string; avatarType: string }) => ({ handle: u.handle, displayName: u.displayName, hasAvatar: Boolean(u.avatarType) });

export type PlannerInput = {
  title: string;
  kind: string;
  startsAt: string;
  endsAt?: string | null;
  venue?: string;
  description?: string;
  capacity?: number | null;
  dressCode?: string;
  showGuestList?: boolean;
  giftListCode?: string;
};

function validDates(startsAt: Date, endsAt: Date | null) {
  if (Number.isNaN(startsAt.getTime())) throw new ValidationError("Pick a start time.");
  if (endsAt && Number.isNaN(endsAt.getTime())) throw new ValidationError("The end time is not valid.");
  if (endsAt && endsAt <= startsAt) throw new ValidationError("The event has to end after it starts.");
}

async function checkGiftList(code: string | undefined, userId: string) {
  const clean = (code ?? "").trim();
  if (!clean) return "";
  const occasion = await prisma.occasion.findUnique({
    where: { code: clean },
    select: { organizerId: true, members: { where: { userId }, select: { userId: true } } },
  });
  if (!occasion || (occasion.organizerId !== userId && occasion.members.length === 0)) {
    throw new ValidationError("Pick one of your own gift lists to attach.");
  }
  return clean;
}

async function uniqueCode() {
  for (let i = 0; i < 8; i++) {
    const code = santaCode();
    if (!(await prisma.plannerEvent.findUnique({ where: { code }, select: { id: true } }))) return code;
  }
  throw new ConflictError("Could not make an event link. Try again.");
}

export async function createPlannerEvent(organizer: PublicUser, input: PlannerInput) {
  if (!KINDS.has(input.kind)) throw new ValidationError("Pick a type of event.");
  const startsAt = new Date(input.startsAt);
  const endsAt = input.endsAt ? new Date(input.endsAt) : null;
  validDates(startsAt, endsAt);
  if (startsAt.getTime() < Date.now() - DAY) throw new ValidationError("Pick a start time that has not passed.");
  const capacity = input.capacity ?? null;
  if (capacity !== null && (!Number.isInteger(capacity) || capacity < 1 || capacity > MAX_CAPACITY)) throw new ValidationError("Capacity is a whole number of people.");
  const live = await prisma.plannerEvent.count({ where: { organizerId: organizer.id, status: "OPEN", startsAt: { gte: new Date(Date.now() - DAY) } } });
  if (live >= PLANNER_EVENT_CAP) throw new ValidationError(`You can run ${PLANNER_EVENT_CAP} upcoming events at once.`);
  const giftListCode = await checkGiftList(input.giftListCode, organizer.id);
  const code = await uniqueCode();
  return prisma.plannerEvent.create({
    data: {
      code,
      title: cleanText(input.title, 80),
      kind: input.kind as PlannerKind,
      description: cleanText(input.description ?? "", 1000),
      venue: cleanText(input.venue ?? "", 160),
      startsAt,
      endsAt,
      capacity,
      dressCode: cleanText(input.dressCode ?? "", 80),
      showGuestList: input.showGuestList ?? true,
      giftListCode,
      organizerId: organizer.id,
      // The host is going. This keeps the head count honest from the first minute.
      rsvps: { create: { userId: organizer.id, status: "GOING", guests: 0 } },
    },
    select: { code: true },
  });
}

type Counts = { going: number; maybe: number; no: number; headcount: number };
const noCounts = (): Counts => ({ going: 0, maybe: 0, no: 0, headcount: 0 });

/** Everyone's RSVP counts for a set of events in one query. */
async function countsFor(eventIds: string[]): Promise<Map<string, Counts>> {
  const out = new Map<string, Counts>(eventIds.map((id) => [id, noCounts()]));
  if (eventIds.length === 0) return out;
  const rows = await prisma.plannerRsvp.groupBy({
    by: ["eventId", "status"],
    where: { eventId: { in: eventIds } },
    _count: { _all: true },
    _sum: { guests: true },
  });
  for (const r of rows) {
    const c = out.get(r.eventId)!;
    const n = r._count._all;
    if (r.status === "GOING") {
      c.going = n;
      c.headcount = n + (r._sum.guests ?? 0);
    } else if (r.status === "MAYBE") c.maybe = n;
    else c.no = n;
  }
  return out;
}

export async function listPlannerEvents(userId: string, opts: { cursor?: string | null; take?: number; past?: boolean } = {}) {
  const take = Math.min(Math.max(opts.take ?? 30, 1), 50);
  const since = new Date(Date.now() - DAY);
  const rows = await prisma.plannerEvent.findMany({
    where: {
      OR: [{ organizerId: userId }, { rsvps: { some: { userId, status: { not: "NO" } } } }],
      startsAt: opts.past ? { lt: since } : { gte: since },
      ...(opts.past ? {} : { status: "OPEN" as const }),
    },
    orderBy: [{ startsAt: opts.past ? "desc" : "asc" }, { id: "asc" }],
    take: take + 1,
    ...(opts.cursor ? { cursor: { id: opts.cursor }, skip: 1 } : {}),
    select: { id: true, code: true, title: true, kind: true, startsAt: true, venue: true, status: true, capacity: true, organizerId: true },
  });
  const page = rows.slice(0, take);
  const counts = await countsFor(page.map((e) => e.id));
  return {
    events: page.map((e) => {
      const c = counts.get(e.id) ?? noCounts();
      return {
        code: e.code,
        title: e.title,
        kind: e.kind,
        startsAt: e.startsAt.toISOString(),
        venue: e.venue,
        status: e.status,
        capacity: e.capacity,
        going: c.going,
        headcount: c.headcount,
        isOrganizer: e.organizerId === userId,
      };
    }),
    nextCursor: rows.length > take ? page[page.length - 1].id : null,
  };
}

async function load(code: string) {
  const event = await prisma.plannerEvent.findUnique({ where: { code: normalizeSantaCode(code) } });
  if (!event) throw new NotFoundError("That event link does not match an event.");
  return event;
}

function mustOrganize(event: { organizerId: string }, userId: string) {
  if (event.organizerId !== userId) throw new AuthorizationError("Only the organizer can do that.");
}

/** What anyone holding the link may see before signing in. Never guests, notes or the checklist. */
export async function getPlannerPublicPreview(code: string) {
  const normalized = normalizeSantaCode(code);
  if (!normalized) return null;
  const event = await prisma.plannerEvent.findUnique({
    where: { code: normalized },
    select: { id: true, code: true, title: true, kind: true, startsAt: true, venue: true, status: true, capacity: true, organizer: { select: { displayName: true } } },
  });
  if (!event || event.status === "CANCELLED") return null;
  const counts = (await countsFor([event.id])).get(event.id) ?? noCounts();
  return {
    code: event.code,
    title: event.title,
    kind: event.kind,
    organizer: event.organizer.displayName,
    startsAt: event.startsAt.toISOString(),
    venue: event.venue,
    going: counts.going,
    spotsLeft: event.capacity === null ? null : Math.max(0, event.capacity - counts.headcount),
  };
}

export async function getPlannerView(code: string, viewer: PublicUser) {
  const base = await load(code);
  if (base.status === "CANCELLED" && base.organizerId !== viewer.id) throw new NotFoundError("That event was cancelled.");
  const isOrganizer = base.organizerId === viewer.id;
  const showGuests = isOrganizer || base.showGuestList;
  // Everything the page needs, in one round of parallel queries.
  const [organizer, agenda, counts, mine, guests, tasks, giftList] = await Promise.all([
    prisma.user.findUnique({ where: { id: base.organizerId }, select: person }),
    prisma.plannerAgendaItem.findMany({ where: { eventId: base.id }, orderBy: { position: "asc" }, select: { id: true, at: true, title: true, details: true } }),
    countsFor([base.id]),
    prisma.plannerRsvp.findUnique({ where: { eventId_userId: { eventId: base.id, userId: viewer.id } }, select: { status: true, guests: true, note: true } }),
    showGuests
      ? prisma.plannerRsvp.findMany({
          where: { eventId: base.id, status: { in: ["GOING", "MAYBE"] } },
          orderBy: { updatedAt: "asc" },
          take: 200,
          select: { status: true, guests: true, note: isOrganizer, user: { select: person } },
        })
      : Promise.resolve([]),
    isOrganizer ? prisma.plannerTask.findMany({ where: { eventId: base.id }, orderBy: { position: "asc" }, select: { id: true, title: true, done: true } }) : Promise.resolve([]),
    base.giftListCode ? prisma.occasion.findUnique({ where: { code: base.giftListCode }, select: { code: true, title: true } }) : Promise.resolve(null),
  ]);
  const c = counts.get(base.id) ?? noCounts();
  return {
    code: base.code,
    title: base.title,
    kind: base.kind,
    description: base.description,
    venue: base.venue,
    startsAt: base.startsAt.toISOString(),
    endsAt: base.endsAt?.toISOString() ?? null,
    capacity: base.capacity,
    dressCode: base.dressCode,
    status: base.status,
    showGuestList: base.showGuestList,
    organizer: organizer ? publicPerson(organizer) : null,
    isOrganizer,
    counts: { going: c.going, maybe: c.maybe, no: c.no, headcount: c.headcount, spotsLeft: base.capacity === null ? null : Math.max(0, base.capacity - c.headcount) },
    myRsvp: mine,
    guests: guests.map((g) => ({ ...publicPerson(g.user), status: g.status, guests: g.guests, note: isOrganizer && "note" in g ? (g.note as string) : "" })),
    guestListHidden: !showGuests,
    agenda,
    tasks,
    giftList,
  };
}

export async function updatePlannerEvent(code: string, organizer: PublicUser, patch: Partial<PlannerInput>) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  if (event.status === "CANCELLED") throw new ConflictError("This event was cancelled.");
  const data: Prisma.PlannerEventUpdateInput = {};
  if (patch.title !== undefined) data.title = cleanText(patch.title, 80);
  if (patch.kind !== undefined) {
    if (!KINDS.has(patch.kind)) throw new ValidationError("Pick a type of event.");
    data.kind = patch.kind as PlannerKind;
  }
  const startsAt = patch.startsAt !== undefined ? new Date(patch.startsAt) : event.startsAt;
  const endsAt = patch.endsAt !== undefined ? (patch.endsAt ? new Date(patch.endsAt) : null) : event.endsAt;
  validDates(startsAt, endsAt);
  if (patch.startsAt !== undefined) data.startsAt = startsAt;
  if (patch.endsAt !== undefined) data.endsAt = endsAt;
  if (patch.venue !== undefined) data.venue = cleanText(patch.venue, 160);
  if (patch.description !== undefined) data.description = cleanText(patch.description, 1000);
  if (patch.dressCode !== undefined) data.dressCode = cleanText(patch.dressCode, 80);
  if (patch.showGuestList !== undefined) data.showGuestList = patch.showGuestList;
  if (patch.giftListCode !== undefined) data.giftListCode = await checkGiftList(patch.giftListCode, organizer.id);
  if (patch.capacity !== undefined) {
    const cap = patch.capacity;
    if (cap !== null) {
      if (!Number.isInteger(cap) || cap < 1 || cap > MAX_CAPACITY) throw new ValidationError("Capacity is a whole number of people.");
      const now = (await countsFor([event.id])).get(event.id) ?? noCounts();
      if (cap < now.headcount) throw new ConflictError(`${now.headcount} people are already coming. Capacity cannot go below that.`);
    }
    data.capacity = cap;
  }
  await prisma.plannerEvent.update({ where: { id: event.id }, data });
}

export async function cancelPlannerEvent(code: string, organizer: PublicUser) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  await prisma.plannerEvent.update({ where: { id: event.id }, data: { status: "CANCELLED" } });
}

export type RsvpInput = { status: RsvpStatus; guests?: number; note?: string };

/**
 * Sets someone's RSVP. Safe to repeat (it is an upsert), and exact about capacity: the event row is locked
 * for the transaction, so concurrent RSVPs line up one behind another.
 */
export async function rsvpToEvent(code: string, user: PublicUser, input: RsvpInput) {
  const guests = input.status === "GOING" ? input.guests ?? 0 : 0;
  if (!Number.isInteger(guests) || guests < 0 || guests > MAX_PLUS_ONES) throw new ValidationError(`You can bring up to ${MAX_PLUS_ONES} guests.`);
  const normalized = normalizeSantaCode(code);
  return prisma.$transaction(async (tx) => {
    const rows = await tx.$queryRaw<{ id: string; capacity: number | null; status: string; starts_at: Date }[]>`
      SELECT id, capacity, status, starts_at FROM planner_events WHERE code = ${normalized} FOR UPDATE`;
    const event = rows[0];
    if (!event || event.status !== "OPEN") throw new NotFoundError("That event is not taking RSVPs.");
    if (event.starts_at.getTime() < Date.now() - DAY) throw new ConflictError("This event has already happened.");
    if (input.status === "GOING" && event.capacity !== null) {
      const taken = await tx.plannerRsvp.aggregate({
        where: { eventId: event.id, status: "GOING", NOT: { userId: user.id } },
        _count: { _all: true },
        _sum: { guests: true },
      });
      const used = taken._count._all + (taken._sum.guests ?? 0);
      const left = event.capacity - used;
      if (1 + guests > left) throw new ConflictError(left <= 0 ? "This event is full." : `Only ${left} ${left === 1 ? "spot is" : "spots are"} left.`);
    }
    await tx.plannerRsvp.upsert({
      where: { eventId_userId: { eventId: event.id, userId: user.id } },
      update: { status: input.status, guests, note: cleanText(input.note ?? "", 140) },
      create: { eventId: event.id, userId: user.id, status: input.status, guests, note: cleanText(input.note ?? "", 140) },
    });
    return { status: input.status, guests };
  });
}

export async function addAgendaItem(code: string, organizer: PublicUser, input: { at?: string; title: string; details?: string }) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  return prisma.$transaction(async (tx) => {
    const last = await tx.plannerAgendaItem.aggregate({ where: { eventId: event.id }, _count: { _all: true }, _max: { position: true } });
    if (last._count._all >= AGENDA_CAP) throw new ConflictError(`An agenda can have ${AGENDA_CAP} items.`);
    return tx.plannerAgendaItem.create({
      data: { eventId: event.id, at: cleanText(input.at ?? "", 20), title: cleanText(input.title, 100), details: cleanText(input.details ?? "", 240), position: (last._max.position ?? -1) + 1 },
      select: { id: true },
    });
  });
}

export async function removeAgendaItem(code: string, organizer: PublicUser, id: string) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  // Scoped to this event, so one organizer can never remove another's item by guessing an id.
  const done = await prisma.plannerAgendaItem.deleteMany({ where: { id, eventId: event.id } });
  if (done.count !== 1) throw new NotFoundError("That agenda item is not on this event.");
}

export async function addTask(code: string, organizer: PublicUser, title: string) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  return prisma.$transaction(async (tx) => {
    const last = await tx.plannerTask.aggregate({ where: { eventId: event.id }, _count: { _all: true }, _max: { position: true } });
    if (last._count._all >= TASK_CAP) throw new ConflictError(`A checklist can have ${TASK_CAP} items.`);
    return tx.plannerTask.create({ data: { eventId: event.id, title: cleanText(title, 100), position: (last._max.position ?? -1) + 1 }, select: { id: true } });
  });
}

export async function updateTask(code: string, organizer: PublicUser, id: string, patch: { done?: boolean; title?: string }) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  const data: Prisma.PlannerTaskUpdateManyMutationInput = {};
  if (patch.done !== undefined) data.done = patch.done;
  if (patch.title !== undefined) data.title = cleanText(patch.title, 100);
  const done = await prisma.plannerTask.updateMany({ where: { id, eventId: event.id }, data });
  if (done.count !== 1) throw new NotFoundError("That item is not on this checklist.");
}

export async function removeTask(code: string, organizer: PublicUser, id: string) {
  const event = await load(code);
  mustOrganize(event, organizer.id);
  const done = await prisma.plannerTask.deleteMany({ where: { id, eventId: event.id } });
  if (done.count !== 1) throw new NotFoundError("That item is not on this checklist.");
}

/** The fields the calendar file needs. Open to anyone with the link, like the preview. */
export async function getPlannerCalendarData(code: string) {
  const normalized = normalizeSantaCode(code);
  if (!normalized) return null;
  const e = await prisma.plannerEvent.findUnique({
    where: { code: normalized },
    select: { code: true, title: true, description: true, venue: true, startsAt: true, endsAt: true, status: true },
  });
  return e && e.status === "OPEN" ? e : null;
}

export type PlannerView = Awaited<ReturnType<typeof getPlannerView>>;
export type PlannerPreview = NonNullable<Awaited<ReturnType<typeof getPlannerPublicPreview>>>;
