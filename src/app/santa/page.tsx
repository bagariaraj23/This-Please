import Link from "next/link";
import { getViewer } from "@/lib/auth";
import { listSantaEvents } from "@/lib/santa";
import { formatInr } from "@/lib/money";
import { countdownText, santaStatusLabel } from "@/lib/santa-copy";
import { FestivalMark } from "@/components/festival-mark";
import { Flourish, NewYearCountdown } from "@/components/festival-bits";
import { getFestivalState } from "@/lib/festival-server";
import { festivalById } from "@/lib/festivals";
import { SantaJoinForm } from "@/components/santa-join-form";

export const metadata = { title: "Gift exchange — Uphaar" };

export default async function SantaPage() {
  const viewer = await getViewer();
  // The hub is the festival in season. Out of season (a visit to an old link) it keeps the original, Christmas.
  const state = await getFestivalState();
  const f = state.festival ?? festivalById("christmas")!;
  const t = f.copy;
  if (!viewer) {
    return (
      <main className="mx-auto max-w-3xl px-5 pb-20">
        <Flourish className="santa-hero text-center" particles={f.particles} captions={t.tapCaptions}>
          <FestivalMark festival={f} size={72} />
          <h1 className="mt-4 text-5xl">{t.event}</h1>
          <p className="muted mx-auto mt-3 max-w-md text-sm leading-6">{t.hubSubtitle}</p>
          <Link href="/login?next=/santa" className="santa-gold-button mt-6 inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">
            Sign in to start
          </Link>
        </Flourish>
      </main>
    );
  }
  const events = await listSantaEvents(viewer.id);
  const invites = events.filter((e) => e.role === "INVITED");
  const mine = events.filter((e) => e.role !== "INVITED");

  const Card = ({ e }: { e: (typeof events)[number] }) => {
    const countdown = e.status !== "REVEALED" ? countdownText(e.daysLeft) : null;
    return (
      <li className="border-b border-border py-4">
        <Link href={`/s/${e.code}`} className="group flex items-baseline justify-between gap-4">
          <span>
            <span className="display block text-3xl underline-offset-4 group-hover:underline">{e.title}</span>
            <span className="mt-2 flex flex-wrap items-center gap-2">
              <span className="santa-pill">{e.emoji} {e.role === "INVITED" ? "You are invited" : santaStatusLabel(e.status)}</span>
              <span className="santa-pill quiet">{e.eventName}</span>
              <span className="santa-pill quiet">{e.joined} joined</span>
              {countdown && <span className="santa-pill sage">{countdown}</span>}
              {e.budgetPaise ? <span className="santa-pill quiet">{formatInr(e.budgetPaise)}</span> : null}
            </span>
          </span>
          <span aria-hidden="true" className="text-muted-foreground">→</span>
        </Link>
      </li>
    );
  };

  return (
    <main className="mx-auto max-w-3xl space-y-10 px-5 pb-24">
      <Flourish className="santa-hero" particles={f.particles} captions={t.tapCaptions}>
        <div className="flex flex-wrap items-center gap-4">
          <span className="grid size-16 place-items-center rounded-full bg-[#fffbf6]"><FestivalMark festival={f} size={52} /></span>
          <div>
            <p className="kicker kicker-gold">{t.event}</p>
            <h1 className="text-4xl sm:text-5xl">{t.hubTitle}</h1>
          </div>
        </div>
        <p className="muted mt-4 max-w-xl text-sm leading-6">{t.hubSubtitle}</p>
        {f.mechanics.countdown && <div className="mt-4"><NewYearCountdown /></div>}
        <div className="mt-6 grid gap-5 sm:grid-cols-2">
          <div>
            <p className="mb-2 text-sm font-medium">Run your own</p>
            <Link href="/santa/new" className="santa-gold-button inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">
              {t.start}
            </Link>
          </div>
          <div>
            <p className="mb-2 text-sm font-medium">Have a code?</p>
            <SantaJoinForm />
          </div>
        </div>
      </Flourish>

      {invites.length > 0 && (
        <section>
          <h2 className="text-3xl">Invites</h2>
          <ul className="mt-2">{invites.map((e) => <Card key={e.code} e={e} />)}</ul>
        </section>
      )}

      <section>
        <h2 className="text-3xl">Your exchanges</h2>
        {mine.length === 0 ? (
          <div className="mt-4 rounded-2xl border border-border bg-card p-6">
            <FestivalMark festival={f} size={44} />
            <p className="display mt-3 text-2xl">No exchanges yet</p>
            <p className="mt-1 text-sm leading-6 text-muted-foreground">
              Start one for your office, family or friends, or join with a code someone sent you.
            </p>
          </div>
        ) : (
          <ul className="mt-2">{mine.map((e) => <Card key={e.code} e={e} />)}</ul>
        )}
      </section>
    </main>
  );
}
