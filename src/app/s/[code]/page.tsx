import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { santaLookupAllowed } from "@/lib/santa-lookup";
import { getSantaPublicPreview, getSantaView } from "@/lib/santa";
import { normalizeSantaCode } from "@/lib/santa-draw";
import { OpenInApp } from "@/components/open-in-app";
import { SantaBoard } from "@/components/santa-board";
import { FestivalMark } from "@/components/festival-mark";
import { festivalById } from "@/lib/festivals";
import { SantaJoinButton } from "@/components/santa-join-button";

type Params = { params: Promise<{ code: string }> };

/** WhatsApp, iMessage and others read these tags when someone pastes the link. They show only the public preview. */
export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { code } = await params;
  const generic = { title: "Gift exchange — Uphaar" };
  // The tags are another way to look a code up, so they follow the same limit as the page.
  const viewer = await getViewer();
  if (!(await santaLookupAllowed(viewer?.id ?? null))) return generic;
  const preview = await getSantaPublicPreview(code);
  if (!preview) return generic;
  const title = `Join ${preview.organizer}’s ${preview.eventName}`;
  const description = `“${preview.title}” · ${preview.joined} joined. Draw names, keep it secret, and only your giver sees your wishlist.`;
  return { title: `${title} — Uphaar`, description, openGraph: { title, description, type: "website", siteName: "Uphaar" }, twitter: { card: "summary", title, description } };
}

export default async function SantaEventPage({ params }: Params) {
  const { code: raw } = await params;
  const code = normalizeSantaCode(raw);
  const viewer = await getViewer();

  if (!(await santaLookupAllowed(viewer?.id ?? null))) notFound();

  if (viewer) {
    try {
      const view = await getSantaView(code, viewer);
      if (view.preview) return <Landing code={view.code} title={view.title} kind={view.kind} organizer={view.organizer} joined={view.joined} canJoin={view.canJoin} status={view.status} signedIn />;
      return <SantaBoard view={view} />;
    } catch {
      notFound();
    }
  }

  // Anyone with the link sees a friendly preview.
  const preview = await getSantaPublicPreview(code);
  if (!preview) notFound();
  return <Landing {...preview} signedIn={false} />;
}

function Landing(props: { code: string; title: string; kind: string; eventName?: string; organizer: string; joined: number; canJoin: boolean; status: string; signedIn: boolean }) {
  const { code, title, organizer, joined, canJoin, signedIn } = props;
  const f = festivalById(props.kind) ?? festivalById("christmas")!;
  return (
    <main className="mx-auto max-w-xl px-5 pb-24">
      <div className="santa-hero text-center">
        <span className="mx-auto block w-fit"><FestivalMark festival={f} size={84} /></span>
        <p className="kicker kicker-gold mt-5">You are invited</p>
        <h1 className="mt-2 text-4xl sm:text-5xl">{title}</h1>
        <p className="muted mt-3 text-sm leading-6">
          {organizer} is organizing a {f.copy.event}. {joined} {joined === 1 ? "person has" : "people have"} joined so far.
        </p>
        <div className="mt-6 flex flex-col items-center gap-3">
          {canJoin ? (
            signedIn ? (
              <SantaJoinButton code={code} />
            ) : (
              <>
                <Link href={`/login?next=${encodeURIComponent(`/s/${code}`)}`} className="santa-gold-button inline-flex h-11 items-center rounded-lg px-6 text-sm font-medium">
                  Sign in to join
                </Link>
                <p className="muted text-xs">No account yet? You can create one on the next page.</p>
              </>
            )
          ) : (
            <p className="rounded-xl bg-white/10 px-4 py-3 text-sm">
              {props.status === "OPEN" ? "This event is full." : "The names have already been drawn, so no one else can join."}
            </p>
          )}
          <OpenInApp path={`/s/${code}`} />
        </div>
      </div>
      <p className="mt-6 text-center text-xs text-muted-foreground">
        {f.copy.event} on Uphaar: one random loop, so everyone gives once and receives once. Only your {f.copy.giver} sees your wishlist.
      </p>
    </main>
  );
}
