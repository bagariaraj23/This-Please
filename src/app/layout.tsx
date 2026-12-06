import type { Metadata } from "next";
import { Figtree, Fraunces } from "next/font/google";
import "./globals.css";
import { AccountGate } from "@/components/account-gate";
import { NavProgress } from "@/components/nav-progress";
import { SessionKeepAlive } from "@/components/session-keepalive";
import { SiteFooter } from "@/components/site-footer";
import { SiteHeader } from "@/components/site-header";
import { ToastProvider, Toaster } from "@/components/ui/toast";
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

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body className={`${sans.variable} ${display.variable} flex min-h-screen flex-col antialiased`}>
        <ToastProvider>
          <Suspense fallback={null}>
            <NavProgress />
          </Suspense>
          <SessionKeepAlive />
          <SiteHeader />
          <div className="flex flex-1 flex-col">
            <AccountGate>{children}</AccountGate>
          </div>
          <SiteFooter />
          <Toaster />
        </ToastProvider>
      </body>
    </html>
  );
}
