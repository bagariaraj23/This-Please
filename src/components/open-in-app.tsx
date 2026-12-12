"use client";

import { useEffect, useState } from "react";

const PACKAGE = "app.uphaar.uphaar";

/**
 * On a phone, offer to open the invite in the Uphaar app. If the app is not installed, the browser
 * stays on this page, so the website is the fallback.
 * - Android: an intent link with a browser fallback.
 * - iOS and everything else: the app's own address (uphaar://). Nothing happens without the app.
 */
export function OpenInApp({ path, label = "Open in the Uphaar app" }: { path: string; label?: string }) {
  const [href, setHref] = useState<string | null>(null);

  useEffect(() => {
    const ua = navigator.userAgent;
    const mobile = /Android|iPhone|iPad|iPod/i.test(ua);
    if (!mobile) return;
    const web = `${window.location.origin}${path}`;
    if (/Android/i.test(ua)) {
      setHref(`intent://open${path}#Intent;scheme=uphaar;package=${PACKAGE};S.browser_fallback_url=${encodeURIComponent(web)};end`);
    } else {
      setHref(`uphaar://open${path}`);
    }
  }, [path]);

  if (!href) return null;
  return (
    <a
      href={href}
      className="inline-flex h-10 items-center justify-center rounded-lg border border-border bg-card px-4 text-sm font-medium hover:bg-muted"
    >
      {label}
    </a>
  );
}
