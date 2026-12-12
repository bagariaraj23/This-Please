import Link from "next/link";
import { getViewer } from "@/lib/auth";
import { listPlannerEvents } from "@/lib/planner";
import { PLANNER } from "@/lib/festivals";
import { LocalTime } from "@/components/local-time";
import { Flourish } from "@/components/festival-bits";
import { PlannerOpenForm } from "@/components/planner-open-form";

export const metadata = { title: "Events — Uphaar" };

export default async function EventsPage() {
  const viewer = await getViewer();
  const kindOf = (id: string) => PLANNER.kinds.find((k) => k.id === id) ?? PLANNER.kinds[PLANNER.kinds.length - 1];
  const [upcoming, past] = viewer
    ? await Promise.all([listPlannerEvents(viewer.id, { take: 30 }), listPlannerEvents(viewer.id, { take: 5, past: true })])
    : [{ events: [], nextCursor: null }, { events: [], nextCursor: null }];

  return (
    <main className="mx-auto max-w-3xl space-y-10 px-5 pb-24">
      <Flourish className="santa-hero" particles={["🎉", "🎈", "✨", "🎊"]} captions={PLANNER.tapCaptions}>
        <p className="kicker kicker-gold">{PLANNER.name}</p>
        <h1 className="mt-2 text-4xl sm:text-5xl">{PLANNER.hubTitle}</h1>
        <p className="muted mt-3 max-w-xl text-sm leading-6">{PLANNER.hubSubtitle}</p>
        {viewer ? (
          <div className="mt-6 grid gap-5 sm:grid-cols-2">
            <div>
              <p className="mb-2 text-sm font-medium">Host something</p>
              <Link href="/events/new" className="santa-gold-button inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">{PLANNER.start}</Link>
            </div>
            <div>
              <p className="mb-2 text-sm font-medium">Got an invite?</p>
              <PlannerOpenForm />
            </div>
          </div>
        ) : (
          <Link href="/login?next=/events" className="santa-gold-button mt-6 inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">Sign in to start</Link>
        )}
      </Flourish>

      {viewer && (
        <section>
          <h2 className="text-3xl">Coming up</h2>
          {upcoming.events.length === 0 ? (
            <div className="mt-4 rounded-2xl border border-border bg-card p-6">
              <p className="text-3xl" aria-hidden="true">{PLANNER.emoji}</p>
              <p className="display mt-3 text-2xl">Nothing planned yet</p>
              <p className="mt-1 text-sm leading-6 text-muted-foreground">Plan a birthday, a wedding, an office party, a meetup or a tech event. It takes a minute.</p>
            </div>
          ) : (
            <ul className="mt-2">
              {upcoming.events.map((e) => {
                const k = kindOf(e.kind);
                return (
                  <li key={e.code} className="border-b border-border py-4">
                    <Link href={`/e/${e.code}`} className="group flex items-baseline justify-between gap-4">
                      <span>
                        <span className="display block text-3xl underline-offset-4 group-hover:underline">{k.emoji} {e.title}</span>
                        <span className="mt-2 flex flex-wrap items-center gap-2">
                          <span className="santa-pill"><LocalTime iso={e.startsAt} /></span>
                          <span className="santa-pill quiet">{e.going} going{e.headcount > e.going ? ` · ${e.headcount} with guests` : ""}</span>
                          {e.capacity ? <span className="santa-pill sage">{Math.max(0, e.capacity - e.headcount)} spots left</span> : null}
                          {e.isOrganizer && <span className="santa-pill quiet">You host</span>}
                          {e.status === "CANCELLED" && <span className="santa-pill quiet">Cancelled</span>}
                        </span>
                      </span>
                      <span aria-hidden="true" className="text-muted-foreground">→</span>
                    </Link>
                  </li>
                );
              })}
            </ul>
          )}
        </section>
      )}

      {viewer && past.events.length > 0 && (
        <section>
          <h2 className="text-2xl text-muted-foreground">Recently</h2>
          <ul className="mt-2">
            {past.events.map((e) => (
              <li key={e.code} className="border-b border-border py-3">
                <Link href={`/e/${e.code}`} className="text-sm text-muted-foreground hover:text-foreground">{kindOf(e.kind).emoji} {e.title} · <LocalTime iso={e.startsAt} /></Link>
              </li>
            ))}
          </ul>
        </section>
      )}
    </main>
  );
}
