import { prisma } from "@/lib/prisma";
import type { PublicUser } from "@/lib/auth";
import { AuthorizationError, ConflictError, NotFoundError, ValidationError } from "@/lib/errors";
import { cleanText, safeHttpUrl } from "@/lib/security";
import { profileVisibleTo } from "@/lib/visibility";
import {
  SANTA_CLUE_CAP,
  SANTA_CLUE_MAX,
  SANTA_EVENT_CAP,
  SANTA_MAX,
  SANTA_MIN,
  daysUntil,
  drawLoop,
  makeCodenames,
  normalizeSantaCode,
  santaCode,
  spliceOut,
  todayIst,
} from "@/lib/santa-draw";

/**
 * Privacy rules, in one place:
 * - A person only ever gets their own giftee (and clues sent to them). Pairs are never listed,
 *   not even to the organizer, until the organizer reveals the event.
 * - A Santa sees their giftee's wishlist. The giftee never learns who their Santa is before the reveal.
 * - Event membership does not make anyone's page visible to the other members.
 */

const person = { handle: true, displayName: true, avatarType: true } as const;

function publicPerson(u: { handle: string; displayName: string; avatarType: string }) {
  return { handle: u.handle, displayName: u.displayName, hasAvatar: Boolean(u.avatarType) };
}

const isoDay = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : null);

async function uniqueCode() {
  for (let i = 0; i < 8; i++) {
    const code = santaCode();
    const hit = await prisma.santaEvent.findUnique({ where: { code }, select: { id: true } });
    if (!hit) return code;
  }
  throw new ConflictError("Could not make a join code. Try again.");
}

export async function createSantaEvent(
  organizer: PublicUser,
  input: { title: string; note: string; budgetPaise: number | null; exchangeAt: string | null },
) {
  const owned = await prisma.santaEvent.count({
    where: { organizerId: organizer.id, status: { in: ["OPEN", "DRAWN"] } },
  });
  if (owned >= SANTA_EVENT_CAP) {
    throw new ValidationError(`You can run ${SANTA_EVENT_CAP} Secret Santa events at once. Finish one first.`);
  }
  if (input.exchangeAt && input.exchangeAt < todayIst()) {
    throw new ValidationError("Pick an exchange date that has not passed.");
  }
  const code = await uniqueCode();
  const event = await prisma.santaEvent.create({
    data: {
      code,
      title: cleanText(input.title, 80),
      note: cleanText(input.note, 280),
      budgetPaise: input.budgetPaise,
      exchangeAt: input.exchangeAt ? new Date(`${input.exchangeAt}T00:00:00Z`) : null,
      organizerId: organizer.id,
      members: { create: { userId: organizer.id, status: "JOINED" } },
    },
    select: { code: true },
  });
  return event;
}

export async function listSantaEvents(userId: string) {
  const rows = await prisma.santaMember.findMany({
    where: { userId, event: { status: { not: "CANCELLED" } } },
    select: {
      status: true,
      event: {
        select: {
          code: true,
          title: true,
          status: true,
          budgetPaise: true,
          exchangeAt: true,
          organizerId: true,
          createdAt: true,
          _count: { select: { members: { where: { status: "JOINED" } } } },
        },
      },
    },
    orderBy: { event: { createdAt: "desc" } },
  });
  return rows.map((row) => {
    const exchange = isoDay(row.event.exchangeAt);
    return {
      code: row.event.code,
      title: row.event.title,
      status: row.event.status,
      budgetPaise: row.event.budgetPaise,
      exchangeAt: exchange,
      daysLeft: daysUntil(exchange),
      joined: row.event._count.members,
      role: row.event.organizerId === userId ? "ORGANIZER" : row.status === "INVITED" ? "INVITED" : "MEMBER",
    };
  });
}

type Loaded = NonNullable<Awaited<ReturnType<typeof loadEvent>>>;

async function loadEvent(code: string) {
  const normalized = normalizeSantaCode(code);
  if (!normalized) return null;
  return prisma.santaEvent.findUnique({
    where: { code: normalized },
    include: {
      organizer: { select: person },
      members: { include: { user: { select: { id: true, ...person } } }, orderBy: { createdAt: "asc" } },
    },
  });
}

async function mustLoad(code: string): Promise<Loaded> {
  const event = await loadEvent(code);
  if (!event || event.status === "CANCELLED") throw new NotFoundError("That Secret Santa code does not match an event.");
  return event;
}

function mustOrganize(event: Loaded, userId: string) {
  if (event.organizerId !== userId) throw new AuthorizationError("Only the organizer can do that.");
}

const joinedCount = (event: Loaded) => event.members.filter((m) => m.status === "JOINED").length;

/** Moves a drawn event to the reveal when its exchange date has come. */
async function autoReveal(event: Loaded) {
  const day = isoDay(event.exchangeAt);
  if (event.status === "DRAWN" && day && day <= todayIst()) {
    await prisma.santaEvent.updateMany({
      where: { id: event.id, status: "DRAWN" },
      data: { status: "REVEALED", revealedAt: new Date() },
    });
    return (await mustLoad(event.code)) as Loaded;
  }
  return event;
}

async function shelfFor(userId: string) {
  const items = await prisma.wishlistItem.findMany({
    where: { ownerId: userId, occasionId: null, status: { not: "REMOVED" } },
    orderBy: { createdAt: "desc" },
    take: 30,
    select: { id: true, title: true, url: true, imageUrl: true, imageType: true, merchant: true, note: true, amountPaise: true, priority: true },
  });
  return items.map((i) => ({ ...i, url: safeHttpUrl(i.url) ?? "" }));
}

export async function getSantaView(code: string, viewer: PublicUser) {
  let event = await mustLoad(code);
  const me = event.members.find((m) => m.userId === viewer.id);

  if (!me) {
    // A code lets a stranger see only what they need to decide to join.
    return {
      preview: true as const,
      code: event.code,
      title: event.title,
      organizer: event.organizer.displayName,
      joined: joinedCount(event),
      status: event.status,
      canJoin: event.status === "OPEN" && joinedCount(event) < SANTA_MAX,
    };
  }

  event = await autoReveal(event);
  const isOrganizer = event.organizerId === viewer.id;
  const exchange = isoDay(event.exchangeAt);
  const joined = joinedCount(event);
  const revealed = event.status === "REVEALED";

  const base = {
    preview: false as const,
    code: event.code,
    title: event.title,
    note: event.note,
    status: event.status,
    budgetPaise: event.budgetPaise,
    exchangeAt: exchange,
    daysLeft: daysUntil(exchange),
    organizer: publicPerson(event.organizer),
    isOrganizer,
    myStatus: me.status,
    minPeople: SANTA_MIN,
    maxPeople: SANTA_MAX,
    members: event.members.map((m) => ({
      ...publicPerson(m.user),
      status: m.status,
      isOrganizer: m.userId === event.organizerId,
      isMe: m.userId === viewer.id,
    })),
    canDraw: isOrganizer && event.status === "OPEN" && joined >= SANTA_MIN,
    canReveal: isOrganizer && event.status === "DRAWN",
  };

  if (event.status === "OPEN") return { ...base, giftee: null, santa: null, chain: null };

  const [givingTo, receivingFrom] = await Promise.all([
    prisma.santaAssignment.findUnique({ where: { eventId_santaId: { eventId: event.id, santaId: viewer.id } } }),
    prisma.santaAssignment.findUnique({ where: { eventId_gifteeId: { eventId: event.id, gifteeId: viewer.id } } }),
  ]);
  const byId = new Map(event.members.map((m) => [m.userId, m]));

  let giftee = null;
  if (givingTo) {
    const target = byId.get(givingTo.gifteeId);
    const profile = await prisma.user.findUnique({
      where: { id: givingTo.gifteeId },
      select: { ...person, bio: true, likes: true, dislikes: true, sizes: true, city: true, giftNote: true, birthdayDay: true, birthdayMonth: true },
    });
    const [shelf, sent] = await Promise.all([
      // Once the event is revealed the exchange is over: a past Santa keeps the name, not the wishlist.
      revealed ? Promise.resolve([] as Awaited<ReturnType<typeof shelfFor>>) : shelfFor(givingTo.gifteeId),
      prisma.santaClue.findMany({
        where: { eventId: event.id, santaId: viewer.id },
        orderBy: { createdAt: "asc" },
        select: { id: true, text: true, createdAt: true },
      }),
    ]);
    if (profile && target) {
      giftee = {
        ...publicPerson(profile),
        bio: revealed ? "" : profile.bio,
        likes: revealed ? "" : profile.likes,
        dislikes: revealed ? "" : profile.dislikes,
        sizes: revealed ? "" : profile.sizes,
        city: revealed ? "" : profile.city,
        giftNote: revealed ? "" : profile.giftNote,
        birthdayDay: revealed ? null : profile.birthdayDay,
        birthdayMonth: revealed ? null : profile.birthdayMonth,
        shelf,
        cluesSent: sent.map((c) => ({ id: c.id, text: c.text, sentAt: c.createdAt.toISOString() })),
        cluesLeft: Math.max(0, SANTA_CLUE_CAP - sent.length),
        guessedMe: revealed ? byId.get(givingTo.gifteeId)?.guessUserId === viewer.id : null,
      };
    }
  }

  let santa = null;
  if (receivingFrom) {
    const santaMember = byId.get(receivingFrom.santaId);
    const clues = await prisma.santaClue.findMany({
      where: { eventId: event.id, gifteeId: viewer.id },
      orderBy: { createdAt: "asc" },
      select: { id: true, text: true, createdAt: true },
    });
    const guessed = me.guessUserId ? byId.get(me.guessUserId) : null;
    santa = {
      // The codename is all a giftee learns about their Santa until the reveal.
      codename: santaMember?.codename ?? "Your Secret Santa",
      clues: clues.map((c) => ({ id: c.id, text: c.text, sentAt: c.createdAt.toISOString() })),
      guess: guessed ? publicPerson(guessed.user) : null,
      canGuess: event.status === "DRAWN" && !me.guessUserId,
      revealed: revealed && santaMember ? { ...publicPerson(santaMember.user), correct: me.guessUserId === santaMember.userId } : null,
    };
  }

  let chain = null;
  if (revealed) {
    const all = await prisma.santaAssignment.findMany({ where: { eventId: event.id } });
    const pairs = all
      .map((a) => ({ santa: byId.get(a.santaId), giftee: byId.get(a.gifteeId) }))
      .filter((p) => p.santa && p.giftee)
      .map((p) => ({ santa: publicPerson(p.santa!.user), giftee: publicPerson(p.giftee!.user), codename: p.santa!.codename }));
    const correct = event.members.filter((m) => {
      const a = all.find((x) => x.gifteeId === m.userId);
      return a && m.guessUserId === a.santaId;
    });
    chain = {
      pairs,
      guessesMade: event.members.filter((m) => m.guessUserId).length,
      correctGuessers: correct.map((m) => publicPerson(m.user)),
    };
  }

  return { ...base, giftee, santa, chain };
}

export async function joinSanta(code: string, user: PublicUser) {
  const event = await mustLoad(code);
  const me = event.members.find((m) => m.userId === user.id);
  if (me?.status === "JOINED") return event.code;
  if (event.status !== "OPEN") throw new ConflictError("The names have been drawn, so this event is closed to new people.");
  if (joinedCount(event) >= SANTA_MAX) throw new ConflictError(`This event is full (${SANTA_MAX} people).`);
  await prisma.santaMember.upsert({
    where: { eventId_userId: { eventId: event.id, userId: user.id } },
    update: { status: "JOINED" },
    create: { eventId: event.id, userId: user.id, status: "JOINED" },
  });
  // Two people joining at once can both pass the check above. Count again, and the late one steps back out.
  const now = await prisma.santaMember.count({ where: { eventId: event.id, status: "JOINED" } });
  if (now > SANTA_MAX) {
    await prisma.santaMember.delete({ where: { eventId_userId: { eventId: event.id, userId: user.id } } });
    throw new ConflictError(`This event is full (${SANTA_MAX} people).`);
  }
  return event.code;
}

export async function leaveSanta(code: string, user: PublicUser) {
  const event = await mustLoad(code);
  if (event.organizerId === user.id) throw new ConflictError("You organize this event. Cancel it instead of leaving.");
  const me = event.members.find((m) => m.userId === user.id);
  if (!me) throw new NotFoundError("You are not in this event.");
  if (event.status !== "OPEN") throw new ConflictError("The names are drawn. Ask the organizer to remove you.");
  await prisma.santaMember.delete({ where: { eventId_userId: { eventId: event.id, userId: user.id } } });
}

export async function inviteToSanta(code: string, organizer: PublicUser, handle: string) {
  const event = await mustLoad(code);
  mustOrganize(event, organizer.id);
  if (event.status !== "OPEN") throw new ConflictError("Invites close once the names are drawn.");
  const target = await prisma.user.findUnique({ where: { handle: handle.trim().toLowerCase() }, select: { id: true, listed: true } });
  // Same discovery rule as everywhere else: listed pages, or people you already share a list with.
  if (!target || target.id === organizer.id || !(await profileVisibleTo(organizer.id, target))) {
    throw new NotFoundError("No one with that page name. Share the join code instead.");
  }
  if (event.members.some((m) => m.userId === target.id)) throw new ConflictError("They are already invited.");
  if (event.members.length >= SANTA_MAX) throw new ConflictError(`This event is full (${SANTA_MAX} people).`);
  await prisma.santaMember.create({ data: { eventId: event.id, userId: target.id, status: "INVITED" } });
}

export async function drawSanta(code: string, organizer: PublicUser) {
  const event = await mustLoad(code);
  mustOrganize(event, organizer.id);
  if (event.status !== "OPEN") throw new ConflictError("The names are already drawn.");
  const joined = event.members.filter((m) => m.status === "JOINED");
  if (joined.length < SANTA_MIN) throw new ValidationError(`You need at least ${SANTA_MIN} people who have joined.`);
  const pairs = drawLoop(joined.map((m) => m.userId));
  const names = makeCodenames(joined.length);
  const byGiver = new Map(pairs.map((p, i) => [p.santaId, names[i]]));
  await prisma.$transaction(async (tx) => {
    const locked = await tx.santaEvent.updateMany({
      where: { id: event.id, status: "OPEN" },
      data: { status: "DRAWN", drawnAt: new Date() },
    });
    if (locked.count !== 1) throw new ConflictError("The names are already drawn.");
    // People who never accepted their invite are not in the draw.
    await tx.santaMember.deleteMany({ where: { eventId: event.id, status: "INVITED" } });
    await tx.santaAssignment.createMany({ data: pairs.map((p) => ({ eventId: event.id, ...p })) });
    for (const m of joined) {
      await tx.santaMember.update({
        where: { eventId_userId: { eventId: event.id, userId: m.userId } },
        data: { codename: byGiver.get(m.userId) ?? "" },
      });
    }
  });
}

export async function removeSantaMember(code: string, organizer: PublicUser, handle: string) {
  const event = await mustLoad(code);
  mustOrganize(event, organizer.id);
  const target = event.members.find((m) => m.user.handle === handle.trim().toLowerCase());
  if (!target) throw new NotFoundError("That person is not in this event.");
  if (target.userId === organizer.id) throw new ConflictError("Cancel the event instead of removing yourself.");
  if (event.status === "REVEALED") throw new ConflictError("The event is revealed.");
  if (event.status === "OPEN") {
    await prisma.santaMember.delete({ where: { eventId_userId: { eventId: event.id, userId: target.userId } } });
    return;
  }
  const joined = event.members.filter((m) => m.status === "JOINED").length;
  if (joined <= SANTA_MIN) throw new ConflictError(`Fewer than ${SANTA_MIN} people would be left. Cancel the event and start again.`);
  const current = await prisma.santaAssignment.findMany({ where: { eventId: event.id } });
  const next = spliceOut(current, target.userId);
  await prisma.$transaction(async (tx) => {
    await tx.santaAssignment.deleteMany({ where: { eventId: event.id } });
    await tx.santaAssignment.createMany({ data: next.map((p) => ({ eventId: event.id, ...p })) });
    await tx.santaClue.deleteMany({ where: { eventId: event.id, OR: [{ santaId: target.userId }, { gifteeId: target.userId }] } });
    await tx.santaMember.updateMany({ where: { eventId: event.id, guessUserId: target.userId }, data: { guessUserId: null, guessedAt: null } });
    await tx.santaMember.delete({ where: { eventId_userId: { eventId: event.id, userId: target.userId } } });
  });
}

export async function cancelSanta(code: string, organizer: PublicUser) {
  const event = await mustLoad(code);
  mustOrganize(event, organizer.id);
  await prisma.$transaction([
    // Pairs and clues are deleted, so a cancelled event leaves nothing to leak.
    prisma.santaAssignment.deleteMany({ where: { eventId: event.id } }),
    prisma.santaClue.deleteMany({ where: { eventId: event.id } }),
    prisma.santaEvent.update({ where: { id: event.id }, data: { status: "CANCELLED" } }),
  ]);
}

export async function sendSantaClue(code: string, santa: PublicUser, text: string) {
  const event = await mustLoad(code);
  if (event.status !== "DRAWN") throw new ConflictError("Clues can be sent after the draw and before the reveal.");
  const clean = cleanText(text, SANTA_CLUE_MAX);
  if (clean.length < 2) throw new ValidationError("Write a short clue.");
  const mine = await prisma.santaAssignment.findUnique({ where: { eventId_santaId: { eventId: event.id, santaId: santa.id } } });
  if (!mine) throw new NotFoundError("You are not drawn in this event.");
  const sent = await prisma.santaClue.count({ where: { eventId: event.id, santaId: santa.id } });
  if (sent >= SANTA_CLUE_CAP) throw new ConflictError(`You have used all ${SANTA_CLUE_CAP} clues.`);
  const made = await prisma.santaClue.create({ data: { eventId: event.id, santaId: santa.id, gifteeId: mine.gifteeId, text: clean } });
  // Parallel requests can slip past the count above. Count again and drop the extra.
  const total = await prisma.santaClue.count({ where: { eventId: event.id, santaId: santa.id } });
  if (total > SANTA_CLUE_CAP) {
    await prisma.santaClue.delete({ where: { id: made.id } });
    throw new ConflictError(`You have used all ${SANTA_CLUE_CAP} clues.`);
  }
}

export async function guessSanta(code: string, user: PublicUser, handle: string) {
  const event = await mustLoad(code);
  if (event.status !== "DRAWN") throw new ConflictError("Guesses are open between the draw and the reveal.");
  const me = event.members.find((m) => m.userId === user.id);
  if (!me || me.status !== "JOINED") throw new NotFoundError("You are not in this event.");
  if (me.guessUserId) throw new ConflictError("You already made your guess.");
  const target = event.members.find((m) => m.user.handle === handle.trim().toLowerCase() && m.status === "JOINED");
  if (!target || target.userId === user.id) throw new ValidationError("Pick someone else from the event.");
  const done = await prisma.santaMember.updateMany({
    where: { eventId: event.id, userId: user.id, guessUserId: null },
    data: { guessUserId: target.userId, guessedAt: new Date() },
  });
  if (done.count !== 1) throw new ConflictError("You already made your guess.");
}

export async function revealSanta(code: string, organizer: PublicUser) {
  const event = await mustLoad(code);
  mustOrganize(event, organizer.id);
  if (event.status !== "DRAWN") throw new ConflictError("Draw the names before the reveal.");
  await prisma.santaEvent.updateMany({ where: { id: event.id, status: "DRAWN" }, data: { status: "REVEALED", revealedAt: new Date() } });
}

/** True when the viewer is the Santa of this person in an event that has been drawn and not yet revealed. */
export async function santaSees(viewerId: string | null, ownerId: string) {
  if (!viewerId) return false;
  const hit = await prisma.santaAssignment.findFirst({
    // Only while the exchange is on. After Reveal Day, or if the event is cancelled, the access ends.
    where: { santaId: viewerId, gifteeId: ownerId, event: { status: "DRAWN" } },
    select: { id: true },
  });
  return Boolean(hit);
}

/** True when two people are in the same live event, enough to show each other's small photo. */
export async function santaMates(viewerId: string | null, userId: string) {
  if (!viewerId) return false;
  if (viewerId === userId) return true;
  const hit = await prisma.santaMember.findFirst({
    where: { userId: viewerId, event: { status: { not: "CANCELLED" }, members: { some: { userId } } } },
    select: { userId: true },
  });
  return Boolean(hit);
}

/**
 * What anyone holding a join link may see before signing in: the event name, who runs it,
 * and how many have joined. No names of members and nothing about pairs.
 */
export async function getSantaPublicPreview(code: string) {
  const normalized = normalizeSantaCode(code);
  if (!normalized) return null;
  const event = await prisma.santaEvent.findUnique({
    where: { code: normalized },
    select: {
      code: true,
      title: true,
      status: true,
      organizer: { select: { displayName: true } },
      _count: { select: { members: { where: { status: "JOINED" } } } },
    },
  });
  if (!event || event.status === "CANCELLED") return null;
  return {
    code: event.code,
    title: event.title,
    organizer: event.organizer.displayName,
    joined: event._count.members,
    status: event.status,
    canJoin: event.status === "OPEN" && event._count.members < SANTA_MAX,
  };
}

export type SantaView = Awaited<ReturnType<typeof getSantaView>>;
export type SantaPreview = NonNullable<Awaited<ReturnType<typeof getSantaPublicPreview>>>;
