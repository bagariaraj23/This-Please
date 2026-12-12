import type { Metadata, Viewport } from "next";
import { Figtree, Fraunces } from "next/font/google";
import "./globals.css";
import { AccountGate } from "@/components/account-gate";
import { NavProgress } from "@/components/nav-progress";
import { SessionKeepAlive } from "@/components/session-keepalive";
import { SiteFooter } from "@/components/site-footer";
import { SiteHeader } from "@/components/site-header";
import { ToastProvider, Toaster } from "@/components/ui/toast";
import { festivalCss } from "@/lib/festival-css";
import { getFestivalState } from "@/lib/festival-server";
import { MODE_SCRIPT } from "@/lib/look";
import { FestivalFx } from "@/components/festival-fx";
import { DevFestivalParam } from "@/components/dev-festival-param";
import { Suspense } from "react";

const sans = Figtree({
  subsets: ["latin"],
  variable: "--font-figtree",
});

const display = Fraunces({
  subsets: ["latin"],
  axes: ["SOFT", "opsz"],
  variable: "--font-display",
});

export const metadata: Metadata = {
  title: "Uphaar — Gifting, sorted",
  description:
    "Gifting, sorted. Share one link for a farewell, birthday, or trip fund. They list what they want. You select a gift or chip in, without doubling up.",
};

export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#f7f3ec" },
    { media: "(prefers-color-scheme: dark)", color: "#1c1814" },
  ],
};

export default async function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const state = await getFestivalState();
  return (
    <html lang="en" data-look={state.look} className={`${sans.variable} ${display.variable}`} suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: MODE_SCRIPT }} />
        {state.festival && <style dangerouslySetInnerHTML={{ __html: festivalCss(state.festival) }} />}
      </head>
      <body className="flex min-h-screen flex-col antialiased">
        <ToastProvider>
          <Suspense fallback={null}>
            <NavProgress />
          </Suspense>
          <SessionKeepAlive />
          <SiteHeader state={state} />
          <div className="flex flex-1 flex-col">
            <AccountGate>{children}</AccountGate>
          </div>
          <SiteFooter state={state} />
          <Toaster />
          <FestivalFx festival={state.festival} />
          {state.devTools && <DevFestivalParam />}
        </ToastProvider>
      </body>
    </html>
  );
}
