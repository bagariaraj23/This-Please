import Link from "next/link";
import { getViewer } from "@/lib/auth";
import { BrandMark } from "@/components/brand-mark";
import { Portrait } from "@/components/portrait";
import { FestivalDisc } from "@/components/festival-mark";
import type { FestivalState } from "@/lib/festival-server";
import { PLANNER } from "@/lib/festivals";

export async function SiteHeader({ state }: { state: FestivalState }) {
  const viewer = await getViewer();

  return (
    <header className="mx-auto flex w-full max-w-5xl flex-wrap items-center justify-between gap-x-4 gap-y-2 px-5 py-5">
      <Link href="/" className="inline-flex max-w-full flex-wrap items-center gap-2.5">
        <BrandMark size={28} />
        <span className="inline-flex flex-wrap items-baseline gap-x-2.5">
          <span className="display text-2xl tracking-tight">Uphaar</span>
          <span className="text-sm text-muted-foreground">Gifting, sorted</span>
        </span>
      </Link>
      <nav className="flex flex-wrap items-center gap-x-4 gap-y-1 text-sm">
        <Link href="/home" className="py-1 text-muted-foreground hover:text-foreground">
          Yours
        </Link>
        <Link href="/people" className="py-1 text-muted-foreground hover:text-foreground">
          People
        </Link>
        <Link href="/occasions/new" className="py-1 text-muted-foreground hover:text-foreground">
          New
        </Link>
        {/* The centre of the app's bottom bar is the festival in season; out of season it is the Event Planner. The site mirrors that. */}
        {state.festival ? (
          <>
            <Link href="/events" className="py-1 text-muted-foreground hover:text-foreground">
              {PLANNER.tab}
            </Link>
            <Link href="/santa" className="inline-flex items-center gap-1.5 py-1 font-medium text-foreground hover:text-primary" data-testid="festival-nav">
              <FestivalDisc festival={state.festival} size={26} />
              {state.festival.copy.tab}
            </Link>
          </>
        ) : (
          <Link href="/events" className="inline-flex items-center gap-1.5 py-1 font-medium text-foreground hover:text-primary" data-testid="festival-nav">
            <span className="inline-grid size-[26px] place-items-center rounded-full border border-border bg-[#fffbf6] text-sm shadow-sm" aria-hidden="true">{PLANNER.emoji}</span>
            {PLANNER.tab}
          </Link>
        )}
        {viewer ? (
          <Link href={`/u/${viewer.handle}`} className="inline-flex items-center gap-2 py-1 hover:text-foreground">
            {viewer.hasAvatar && <Portrait small name={viewer.displayName} src={`/api/users/${viewer.handle}/avatar`} />}
            {viewer.displayName.split(" ")[0]}
          </Link>
        ) : (
          <Link href="/login" className="py-1 hover:text-foreground">
            Sign in
          </Link>
        )}
      </nav>
    </header>
  );
}
