import Link from "next/link";
import { ThemeSwitcher } from "@/components/theme-switcher";
import type { FestivalState } from "@/lib/festival-server";

export function SiteFooter({ state }: { state: FestivalState }) {
  return (
    <footer className="mt-auto border-t border-border">
      <div className="mx-auto flex w-full max-w-5xl flex-wrap items-center justify-between gap-x-5 gap-y-4 px-5 py-6 text-xs text-muted-foreground">
        <div className="flex flex-wrap gap-x-5 gap-y-2">
          <Link href="/faq" className="py-1 hover:text-foreground">FAQ</Link>
          <Link href="/privacy" className="py-1 hover:text-foreground">Privacy</Link>
          <Link href="/terms" className="py-1 hover:text-foreground">Terms</Link>
        </div>
        <ThemeSwitcher
          festival={state.festival ? { id: state.festival.id, name: state.festival.name, emoji: state.festival.emoji } : null}
          initialChoice={state.choice}
          devTools={state.devTools}
          source={state.source}
        />
      </div>
    </footer>
  );
}
