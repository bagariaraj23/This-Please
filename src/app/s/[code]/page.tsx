import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { notFound } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { clientAddress, rateLimit } from "@/lib/rate-limit";
import { getSantaPublicPreview, getSantaView } from "@/lib/santa";
import { normalizeSantaCode } from "@/lib/santa-draw";
import { OpenInApp } from "@/components/open-in-app";
import { SantaBoard } from "@/components/santa-board";
import { SantaMark } from "@/components/santa-mark";
import { SantaJoinButton } from "@/components/santa-join-button";

type Params = { params: Promise<{ code: string }> };

/** WhatsApp, iMessage and others read these tags when someone pastes the link. They show only the public preview. */
export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { code } = await params;
  const preview = await getSantaPublicPreview(code);
  if (!preview) return { title: "Secret Santa — Uphaar" };
  const title = `Join ${preview.organizer}’s Secret Santa`;
  const description = `“${preview.title}” · ${preview.joined} joined. Draw names, keep it secret, and only your Santa sees your wishlist.`;
  return { title: `${title} — Uphaar`, description, openGraph: { title, description, type: "website", siteName: "Uphaar" }, twitter: { card: "summary", title, description } };
}

export default async function SantaEventPage({ params }: Params) {
  const { code: raw } = await params;
  const code = normalizeSantaCode(raw);
  const viewer = await getViewer();

  if (viewer) {
    try {
      const view = await getSantaView(code, viewer);
      if (view.preview) return <Landing code={view.code} title={view.title} organizer={view.organizer} joined={view.joined} canJoin={view.canJoin} status={view.status} signedIn />;
      return <SantaBoard view={view} />;
    } catch {
      notFound();
    }
  }

  // Anyone with the link sees a friendly preview. Lookups are limited per address so codes can't be guessed in bulk.
  const request = new Request("http://uphaar.local", { headers: await headers() });
  const address = clientAddress(request) ?? "unknown";
  if (!(await rateLimit(`santa-preview:${address}`, 60, 60 * 1000))) notFound();
  const preview = await getSantaPublicPreview(code);
  if (!preview) notFound();
  return <Landing {...preview} signedIn={false} />;
}

function Landing(props: { code: string; title: string; organizer: string; joined: number; canJoin: boolean; status: string; signedIn: boolean }) {
  const { code, title, organizer, joined, canJoin, signedIn } = props;
  return (
    <main className="mx-auto max-w-xl px-5 pb-24">
      <div className="santa-hero text-center">
        <SantaMark size={84} className="mx-auto" />
        <p className="kicker kicker-gold mt-5">You are invited</p>
        <h1 className="mt-2 text-4xl sm:text-5xl">{title}</h1>
        <p className="muted mt-3 text-sm leading-6">
          {organizer} is organizing a Secret Santa. {joined} {joined === 1 ? "person has" : "people have"} joined so far.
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
        Secret Santa on Uphaar: one random loop, so everyone gives once and receives once. Only your Santa sees your wishlist.
      </p>
    </main>
  );
}
