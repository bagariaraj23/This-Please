import Link from "next/link";
import { ThemeSwitcher } from "@/components/theme-switcher";
import type { Look } from "@/lib/look";

export function SiteFooter({ look }: { look: Look }) {
  return (
    <footer className="mt-auto border-t border-border">
      <div className="mx-auto flex w-full max-w-5xl flex-wrap items-center justify-between gap-x-5 gap-y-4 px-5 py-6 text-xs text-muted-foreground">
        <div className="flex flex-wrap gap-x-5 gap-y-2">
          <Link href="/faq" className="py-1 hover:text-foreground">FAQ</Link>
          <Link href="/privacy" className="py-1 hover:text-foreground">Privacy</Link>
          <Link href="/terms" className="py-1 hover:text-foreground">Terms</Link>
        </div>
        <ThemeSwitcher initialLook={look} />
      </div>
    </footer>
  );
}
