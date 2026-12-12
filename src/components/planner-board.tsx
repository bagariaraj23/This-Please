"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Portrait } from "@/components/portrait";
import { Flourish } from "@/components/festival-bits";
import { LocalTime } from "@/components/local-time";
import { OpenInApp } from "@/components/open-in-app";
import { usePlannerAction } from "@/components/planner-actions";
import { PLANNER } from "@/lib/festivals";
import type { PlannerView } from "@/lib/planner";

const avatar = (p: { handle: string; hasAvatar: boolean }) => (p.hasAvatar ? `/api/users/${p.handle}/avatar` : "");
const mapsLink = (venue: string) => `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(venue)}`;

export function PlannerBoard({ view }: { view: PlannerView }) {
  const { act, busy, toast, router } = usePlannerAction(view.code);
  const kind = PLANNER.kinds.find((k) => k.id === view.kind) ?? PLANNER.kinds[PLANNER.kinds.length - 1];
  const mine = view.myRsvp;
  const [guests, setGuests] = useState(mine?.guests ?? 0);
  const [note, setNote] = useState(mine?.note ?? "");
  const [origin, setOrigin] = useState("");
  const [agendaAt, setAgendaAt] = useState("");
  const [agendaTitle, setAgendaTitle] = useState("");
  const [taskTitle, setTaskTitle] = useState("");
  const [confirmCancel, setConfirmCancel] = useState(false);
  useEffect(() => setOrigin(window.location.origin), []);
  // Ticking a task shows at once, then settles with the server (and rolls back if it says no).
  const [tasks, setTasks] = useState(view.tasks);
  useEffect(() => setTasks(view.tasks), [view.tasks]);
  async function toggleTask(id: string, done: boolean) {
    setTasks((old) => old.map((t) => (t.id === id ? { ...t, done } : t)));
    if (!(await act(`tasks/${id}`, { method: "PATCH", body: { done } }))) setTasks(view.tasks);
  }
  const link = origin ? `${origin}/e/${view.code}` : "";
  const full = view.counts.spotsLeft === 0 && mine?.status !== "GOING";
  const cancelled = view.status === "CANCELLED";

  async function copy(text: string, message: string) {
    try {
      await navigator.clipboard.writeText(text);
      toast.add({ title: message });
    } catch {
      toast.add({ title: "Copy did not work. Select the text and copy it." });
    }
  }
  async function share() {
    const text = `You are invited to "${view.title}" 🎉\n${link}`;
    if (typeof navigator.share === "function") {
      try { await navigator.share({ title: view.title, text, url: link }); } catch { /* cancelled */ }
      return;
    }
    await copy(text, "Invite copied. Paste it in your group chat.");
  }

  const rsvp = (status: "GOING" | "MAYBE" | "NO") => act("rsvp", { body: { status, guests: status === "GOING" ? guests : 0, note: note.trim() } }, status === "GOING" ? "See you there!" : status === "MAYBE" ? "Marked as maybe." : "Marked as not going.");
  const doneTasks = tasks.filter((t) => t.done).length;

  return (
    <main className="mx-auto max-w-3xl space-y-8 px-5 pb-24">
      <Flourish
        className="event-hero"
        particles={[kind.emoji, "✨", "🎉", "🎈"]}
        captions={[kind.tagline, ...PLANNER.tapCaptions]}
        style={{ ["--hero-bg" as string]: kind.hero.bg, ["--hero-fg" as string]: kind.hero.fg }}
      >
        <p className="text-xs font-semibold uppercase tracking-[0.18em]" style={{ color: kind.hero.accent }}>{kind.emoji} {kind.label}</p>
        <h1 className="mt-2 text-4xl sm:text-5xl">{view.title}</h1>
        <div className="mt-4 space-y-1 text-sm" style={{ color: kind.hero.fg }}>
          <p><span aria-hidden="true">🗓️ </span><LocalTime iso={view.startsAt} long />{view.endsAt ? <> to <LocalTime iso={view.endsAt} /></> : null}</p>
          {view.venue && (
            <p>
              <span aria-hidden="true">📍 </span>
              <a href={mapsLink(view.venue)} target="_blank" rel="noreferrer noopener" className="underline underline-offset-4">{view.venue}</a>
            </p>
          )}
          {view.dressCode && <p><span aria-hidden="true">👗 </span>{view.dressCode}</p>}
          {view.organizer && <p className="opacity-80">Hosted by {view.organizer.displayName}</p>}
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="santa-pill" style={{ background: kind.hero.accent, color: kind.hero.bg }}>{view.counts.going} going{view.counts.headcount > view.counts.going ? ` · ${view.counts.headcount} with guests` : ""}</span>
          {view.counts.maybe > 0 && <span className="santa-pill quiet">{view.counts.maybe} maybe</span>}
          {view.counts.spotsLeft !== null && <span className="santa-pill quiet">{view.counts.spotsLeft} spots left</span>}
          {cancelled && <span className="santa-pill quiet">Cancelled</span>}
        </div>
      </Flourish>

      {view.description.trim() && <p className="whitespace-pre-line text-sm leading-7">{view.description}</p>}

      {!cancelled && (
        <section className="space-y-4 rounded-2xl border border-border bg-card p-5" data-testid="rsvp">
          <div className="flex items-baseline justify-between gap-3">
            <h2 className="text-3xl">Are you coming?</h2>
            {mine && <span className="santa-pill sage">You said {mine.status === "GOING" ? "going" : mine.status === "MAYBE" ? "maybe" : "no"}</span>}
          </div>
          {full ? (
            <p className="rounded-xl bg-muted px-4 py-3 text-sm text-muted-foreground">This event is full. You can still say maybe, in case a spot opens up.</p>
          ) : (
            <div className="flex flex-wrap items-center gap-3">
              <label className="text-sm">
                Bringing
                <select value={guests} onChange={(e) => setGuests(Number(e.target.value))} className="mx-2 h-9 rounded-lg border border-input bg-card px-2 text-sm" aria-label="Plus ones">
                  {[0, 1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{n === 0 ? "just me" : `${n} ${n === 1 ? "guest" : "guests"}`}</option>)}
                </select>
              </label>
            </div>
          )}
          <Input value={note} onChange={(e) => setNote(e.target.value)} maxLength={140} placeholder="A note for the host, optional" aria-label="Note for the host" className="h-10" />
          <div className="flex flex-wrap gap-3">
            <Button type="button" className="h-10 px-5" disabled={busy || full} onClick={() => rsvp("GOING")}>I’m going</Button>
            <Button type="button" variant="outline" className="h-10 px-5" disabled={busy} onClick={() => rsvp("MAYBE")}>Maybe</Button>
            <Button type="button" variant="outline" className="h-10 px-5" disabled={busy} onClick={() => rsvp("NO")}>Can’t make it</Button>
          </div>
        </section>
      )}

      <section className="space-y-3">
        <h2 className="text-3xl">Who is coming</h2>
        {view.guestListHidden ? (
          <p className="rounded-xl bg-muted px-4 py-3 text-sm text-muted-foreground">The host keeps the guest list private. {view.counts.going} {view.counts.going === 1 ? "person is" : "people are"} going.</p>
        ) : view.guests.length === 0 ? (
          <p className="rounded-xl bg-muted px-4 py-3 text-sm text-muted-foreground">No one yet. Be the first.</p>
        ) : (
          <ul className="rounded-2xl border border-border bg-card px-5">
            {view.guests.map((g, i) => (
              <li key={g.handle} className={`flex items-center gap-3 py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                <Portrait small name={g.displayName} src={avatar(g)} />
                <div className="min-w-0 flex-1">
                  <p className="text-sm font-medium">{g.displayName}{g.guests > 0 ? ` +${g.guests}` : ""}</p>
                  {g.note && <p className="text-xs text-muted-foreground">“{g.note}”</p>}
                </div>
                <span className={`santa-pill ${g.status === "GOING" ? "sage" : "quiet"}`}>{g.status === "GOING" ? "Going" : "Maybe"}</span>
              </li>
            ))}
          </ul>
        )}
      </section>

      {(view.agenda.length > 0 || view.isOrganizer) && (
        <section className="space-y-3" data-testid="agenda">
          <h2 className="text-3xl">Agenda</h2>
          {view.agenda.length === 0 && <p className="text-sm text-muted-foreground">Add what happens when, so guests know what to expect.</p>}
          <ol className="rounded-2xl border border-border bg-card px-5">
            {view.agenda.map((a, i) => (
              <li key={a.id} className={`flex items-start gap-4 py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                <span className="w-20 shrink-0 text-sm font-semibold text-primary">{a.at || "·"}</span>
                <div className="min-w-0 flex-1">
                  <p className="text-sm font-medium">{a.title}</p>
                  {a.details && <p className="text-xs text-muted-foreground">{a.details}</p>}
                </div>
                {view.isOrganizer && (
                  <button type="button" className="text-xs text-muted-foreground hover:text-destructive" aria-label={`Remove ${a.title}`} onClick={() => act(`agenda/${a.id}`, { method: "DELETE" })}>Remove</button>
                )}
              </li>
            ))}
          </ol>
          {view.isOrganizer && (
            <form className="flex flex-wrap gap-2" onSubmit={async (e) => { e.preventDefault(); if (!agendaTitle.trim()) return; if (await act("agenda", { body: { at: agendaAt.trim(), title: agendaTitle.trim() } })) { setAgendaAt(""); setAgendaTitle(""); } }}>
              <Input value={agendaAt} onChange={(e) => setAgendaAt(e.target.value)} placeholder="6:30 pm" aria-label="Time" className="h-10 w-28" maxLength={20} />
              <Input value={agendaTitle} onChange={(e) => setAgendaTitle(e.target.value)} placeholder="Cake and candles" aria-label="What happens" className="h-10 min-w-[10rem] flex-1" maxLength={100} />
              <Button type="submit" variant="outline" className="h-10 px-4" disabled={busy}>Add</Button>
            </form>
          )}
        </section>
      )}

      {view.giftList && (
        <Link href={`/o/${view.giftList.code}`} className="block rounded-2xl bg-[var(--tint-sage)] p-5 text-[var(--on-sage)]" data-testid="gift-list">
          <p className="kicker" style={{ color: "inherit" }}>Gifts</p>
          <p className="display mt-1 text-2xl">{view.giftList.title}</p>
          <p className="mt-1 text-sm">See what {view.organizer?.displayName.split(" ")[0] ?? "the host"} would love, and claim something so it is not bought twice. →</p>
        </Link>
      )}

      {view.isOrganizer && (
        <section className="space-y-3" data-testid="checklist">
          <div className="flex items-baseline justify-between">
            <h2 className="text-3xl">Your checklist</h2>
            {tasks.length > 0 && <span className="text-xs text-muted-foreground">{doneTasks} of {tasks.length} done · only you see this</span>}
          </div>
          <ul className="rounded-2xl border border-border bg-card px-5">
            {tasks.length === 0 && <li className="py-3 text-sm text-muted-foreground">Cake, playlist, chairs, a plan for the last guest standing.</li>}
            {tasks.map((t, i) => (
              <li key={t.id} className={`flex items-center gap-3 py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                <input type="checkbox" checked={t.done} onChange={() => toggleTask(t.id, !t.done)} aria-label={t.title} />
                <span className={`flex-1 text-sm ${t.done ? "text-muted-foreground line-through" : ""}`}>{t.title}</span>
                <button type="button" className="text-xs text-muted-foreground hover:text-destructive" aria-label={`Remove ${t.title}`} onClick={() => act(`tasks/${t.id}`, { method: "DELETE" })}>Remove</button>
              </li>
            ))}
          </ul>
          <form className="flex gap-2" onSubmit={async (e) => { e.preventDefault(); if (!taskTitle.trim()) return; if (await act("tasks", { body: { title: taskTitle.trim() } })) setTaskTitle(""); }}>
            <Input value={taskTitle} onChange={(e) => setTaskTitle(e.target.value)} placeholder="Order the cake" aria-label="New task" className="h-10 flex-1" maxLength={100} />
            <Button type="submit" variant="outline" className="h-10 px-4" disabled={busy}>Add</Button>
          </form>
        </section>
      )}

      <div className="flex flex-wrap items-center gap-3 border-t border-border pt-6">
        <Button type="button" className="h-10 px-4" onClick={share} disabled={!link}>Share invite</Button>
        <Button type="button" variant="outline" className="h-10 px-4" onClick={() => copy(link, "Link copied.")} disabled={!link}>Copy link</Button>
        <a href={`/api/planner/${view.code}/calendar`} className="inline-flex h-10 items-center rounded-lg border border-border bg-card px-4 text-sm font-medium hover:bg-muted">Add to calendar</a>
        <OpenInApp path={`/e/${view.code}`} />
      </div>

      {view.isOrganizer && !cancelled && (
        <div className="flex flex-wrap items-center gap-4 text-sm">
          <Link href={`/e/${view.code}/edit`} className="text-muted-foreground underline-offset-4 hover:text-foreground hover:underline">Edit details</Link>
          <button type="button" className="text-destructive underline-offset-4 hover:underline" onClick={() => setConfirmCancel(true)}>Cancel this event</button>
        </div>
      )}
      <Link href="/events" className="block text-sm text-muted-foreground underline-offset-4 hover:text-foreground hover:underline">All your events</Link>

      {confirmCancel && (
        <div className="fixed inset-0 z-50 grid place-items-center bg-black/50 p-5" role="dialog" aria-modal="true" aria-label="Cancel this event?">
          <div className="w-full max-w-sm space-y-4 rounded-3xl border border-border bg-popover p-6 shadow-xl">
            <h2 className="text-2xl">Cancel this event?</h2>
            <p className="text-sm leading-6 text-muted-foreground">Guests will no longer be able to open it or RSVP. This cannot be undone.</p>
            <div className="flex justify-end gap-3">
              <Button type="button" variant="outline" className="h-10 px-4" onClick={() => setConfirmCancel(false)}>Not now</Button>
              <Button type="button" className="h-10 px-4" disabled={busy} onClick={async () => { setConfirmCancel(false); if (await act("cancel", {}, "Event cancelled.")) router.push("/events"); }}>Cancel event</Button>
            </div>
          </div>
        </div>
      )}
    </main>
  );
}
