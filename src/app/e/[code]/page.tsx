import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { getPlannerPublicPreview, getPlannerView } from "@/lib/planner";
import { plannerLookupAllowed } from "@/lib/santa-lookup";
import { normalizeSantaCode } from "@/lib/santa-draw";
import { PLANNER } from "@/lib/festivals";
import { LocalTime } from "@/components/local-time";
import { Flourish } from "@/components/festival-bits";
import { OpenInApp } from "@/components/open-in-app";
import { PlannerBoard } from "@/components/planner-board";

type Params = { params: Promise<{ code: string }> };
const kindOf = (id: string) => PLANNER.kinds.find((k) => k.id === id) ?? PLANNER.kinds[PLANNER.kinds.length - 1];

/** Link previews (WhatsApp and others) read these tags, so they show only the public preview and follow the same rate limit. */
export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { code } = await params;
  const generic = { title: "Event — Uphaar" };
  const viewer = await getViewer();
  if (!(await plannerLookupAllowed(viewer?.id ?? null))) return generic;
  const preview = await getPlannerPublicPreview(code);
  if (!preview) return generic;
  const k = kindOf(preview.kind);
  const when = new Intl.DateTimeFormat("en-IN", { weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit", timeZone: "Asia/Kolkata" }).format(new Date(preview.startsAt));
  const title = `${k.emoji} ${preview.title}`;
  const description = `${preview.organizer} invites you · ${when} IST${preview.venue ? ` · ${preview.venue}` : ""} · ${preview.going} going`;
  return { title: `${preview.title} — Uphaar`, description, openGraph: { title, description, type: "website", siteName: "Uphaar" }, twitter: { card: "summary", title, description } };
}

export default async function EventPage({ params }: Params) {
  const { code: raw } = await params;
  const code = normalizeSantaCode(raw);
  const viewer = await getViewer();
  if (!(await plannerLookupAllowed(viewer?.id ?? null))) notFound();

  if (viewer) {
    try {
      return <PlannerBoard view={await getPlannerView(code, viewer)} />;
    } catch {
      notFound();
    }
  }

  const preview = await getPlannerPublicPreview(code);
  if (!preview) notFound();
  const k = kindOf(preview.kind);
  return (
    <main className="mx-auto max-w-xl px-5 pb-24">
      <Flourish className="event-hero text-center" particles={[k.emoji, "✨", "🎉", "🎈"]} captions={[k.tagline, ...PLANNER.tapCaptions]} style={{ ["--hero-bg" as string]: k.hero.bg, ["--hero-fg" as string]: k.hero.fg }}>
        <p className="text-5xl" aria-hidden="true">{k.emoji}</p>
        <p className="mt-3 text-xs font-semibold uppercase tracking-[0.18em]" style={{ color: k.hero.accent }}>You are invited</p>
        <h1 className="mt-2 text-4xl sm:text-5xl">{preview.title}</h1>
        <p className="mt-3 text-sm leading-6">
          {preview.organizer} is hosting a {k.label.toLowerCase()}.<br />
          <span aria-hidden="true">🗓️ </span><LocalTime iso={preview.startsAt} long />
          {preview.venue ? <><br /><span aria-hidden="true">📍 </span>{preview.venue}</> : null}
        </p>
        <p className="mt-3 text-sm opacity-80">{preview.going} going{preview.spotsLeft !== null ? ` · ${preview.spotsLeft} spots left` : ""}</p>
        <div className="mt-6 flex flex-col items-center gap-3">
          <Link href={`/login?next=${encodeURIComponent(`/e/${preview.code}`)}`} className="inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium" style={{ background: k.hero.accent, color: k.hero.bg }}>
            Sign in to RSVP
          </Link>
          <p className="text-xs opacity-80">No account yet? You can create one on the next page.</p>
          <OpenInApp path={`/e/${preview.code}`} />
          <a href={`/api/planner/${preview.code}/calendar`} className="text-xs underline underline-offset-4">Add to calendar</a>
        </div>
      </Flourish>
    </main>
  );
}
