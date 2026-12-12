import Link from "next/link";
import { getViewer } from "@/lib/auth";
import { listSantaEvents } from "@/lib/santa";
import { formatInr } from "@/lib/money";
import { countdownText, santaStatusLabel } from "@/lib/santa-copy";
import { SantaMark } from "@/components/santa-mark";
import { SantaJoinForm } from "@/components/santa-join-form";

export const metadata = { title: "Secret Santa — Uphaar" };

export default async function SantaPage() {
  const viewer = await getViewer();
  if (!viewer) {
    return (
      <main className="mx-auto max-w-3xl px-5 pb-20">
        <div className="santa-hero text-center">
          <SantaMark size={72} className="mx-auto" />
          <h1 className="mt-4 text-5xl">Secret Santa</h1>
          <p className="muted mx-auto mt-3 max-w-md text-sm leading-6">Draw names, keep it secret, and let only your Santa see your wishlist.</p>
          <Link href="/login?next=/santa" className="santa-gold-button mt-6 inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">
            Sign in to start
          </Link>
        </div>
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
              <span className="santa-pill">{e.role === "INVITED" ? "You are invited" : santaStatusLabel(e.status)}</span>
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
      <section className="santa-hero">
        <div className="flex flex-wrap items-center gap-4">
          <span className="grid size-16 place-items-center rounded-full bg-[#fffbf6]"><SantaMark size={52} /></span>
          <div>
            <p className="kicker kicker-gold">Secret Santa</p>
            <h1 className="text-4xl sm:text-5xl">Draw names. Keep it secret.</h1>
          </div>
        </div>
        <p className="muted mt-4 max-w-xl text-sm leading-6">
          Everyone gets one person to gift. Only you know who, and only your Santa sees your wishlist.
        </p>
        <div className="mt-6 grid gap-5 sm:grid-cols-2">
          <div>
            <p className="mb-2 text-sm font-medium">Run your own</p>
            <Link href="/santa/new" className="santa-gold-button inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">
              Start an event
            </Link>
          </div>
          <div>
            <p className="mb-2 text-sm font-medium">Have a code?</p>
            <SantaJoinForm />
          </div>
        </div>
      </section>

      {invites.length > 0 && (
        <section>
          <h2 className="text-3xl">Invites</h2>
          <ul className="mt-2">{invites.map((e) => <Card key={e.code} e={e} />)}</ul>
        </section>
      )}

      <section>
        <h2 className="text-3xl">Your events</h2>
        {mine.length === 0 ? (
          <div className="mt-4 rounded-2xl border border-border bg-card p-6">
            <SantaMark size={44} />
            <p className="display mt-3 text-2xl">No events yet</p>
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
