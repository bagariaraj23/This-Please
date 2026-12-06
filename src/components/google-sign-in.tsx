"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { api } from "@/lib/client";

type GoogleAccounts = {
  accounts: {
    id: {
      initialize: (config: {
        client_id: string;
        callback: (response: { credential?: string }) => void;
        auto_select: boolean;
        cancel_on_tap_outside: boolean;
        use_fedcm_for_button?: boolean;
      }) => void;
      renderButton: (parent: HTMLElement, options: Record<string, string | number>) => void;
    };
  };
};

declare global {
  interface Window {
    google?: GoogleAccounts;
  }
}

function loadGis() {
  if (window.google?.accounts?.id) return Promise.resolve();
  const existing = document.querySelector<HTMLScriptElement>('script[data-gis="1"]');
  if (existing) {
    return new Promise<void>((resolve, reject) => {
      if (window.google?.accounts?.id) resolve();
      existing.addEventListener("load", () => resolve(), { once: true });
      existing.addEventListener("error", () => reject(new Error("Could not load Google sign-in.")), { once: true });
    });
  }
  return new Promise<void>((resolve, reject) => {
    const script = document.createElement("script");
    script.src = "https://accounts.google.com/gsi/client";
    script.async = true;
    script.dataset.gis = "1";
    script.onload = () => resolve();
    script.onerror = () => reject(new Error("Could not load Google sign-in."));
    document.head.appendChild(script);
  });
}

function GoogleMark() {
  return (
    <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true">
      <path fill="#FFC107" d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.3 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 8 3.1l5.7-5.7C34.2 6.1 29.4 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.7-.4-3.5z" />
      <path fill="#FF3D00" d="M6.3 14.7l6.6 4.8C14.7 16 19 12 24 12c3.1 0 5.8 1.2 8 3.1l5.7-5.7C34.2 6.1 29.4 4 24 4 16.3 4 9.6 8.3 6.3 14.7z" />
      <path fill="#4CAF50" d="M24 44c5.2 0 10-2 13.6-5.2l-6.3-5.3C29.3 35.1 26.8 36 24 36c-5.3 0-9.7-3.3-11.3-8l-6.5 5C9.5 39.6 16.2 44 24 44z" />
      <path fill="#1976D2" d="M43.6 20.5H42V20H24v8h11.3c-1.1 3.2-3.5 5.7-6.6 7.1l6.3 5.3C37.4 38.4 44 33 44 24c0-1.3-.1-2.7-.4-3.5z" />
    </svg>
  );
}

export function GoogleSignIn({
  next = "/home",
  mode = "session",
  linked = false,
  onError,
  onLinked,
}: {
  next?: string;
  mode?: "session" | "link";
  linked?: boolean;
  onError?: (message: string) => void;
  onLinked?: (linked: boolean) => void;
}) {
  const router = useRouter();
  const host = useRef<HTMLDivElement>(null);
  const onErrorRef = useRef(onError);
  onErrorRef.current = onError;
  const [clientId, setClientId] = useState<string | null>(null);
  const [known, setKnown] = useState(false);
  const [problem, setProblem] = useState("");
  const [done, setDone] = useState(linked);
  const [waiting, setWaiting] = useState(false);

  useEffect(() => {
    setDone(linked);
  }, [linked]);

  useEffect(() => {
    let cancelled = false;
    fetch("/api/auth/google", { cache: "no-store" })
      .then((response) => response.json() as Promise<{ clientId?: string | null }>)
      .then((config) => {
        if (cancelled) return;
        setClientId(config.clientId || null);
        setKnown(true);
      })
      .catch(() => {
        if (!cancelled) setKnown(true);
      });
    return () => {
      cancelled = true;
    };
  }, []);

  useEffect(() => {
    if (!clientId || done) return;
    let cancelled = false;
    (async () => {
      try {
        await loadGis();
        if (cancelled || !host.current || !window.google) return;
        host.current.replaceChildren();
        window.google.accounts.id.initialize({
          client_id: clientId,
          auto_select: false,
          cancel_on_tap_outside: true,
          use_fedcm_for_button: true,
          callback: (response) => {
            const credential = response.credential;
            if (!credential) {
              onErrorRef.current?.("Google did not return a sign-in token.");
              return;
            }
            setWaiting(true);
            const path = mode === "link" ? "/api/auth/link-google" : "/api/auth/google";
            const body = { idToken: credential };
            void api<{ user?: { accountReady?: boolean } }>(path, { method: "POST", body: JSON.stringify(body) })
              .then((data) => {
                if (mode === "link") {
                  setDone(true);
                  setWaiting(false);
                  onLinked?.(true);
                  router.refresh();
                  return;
                }
                if (data.user?.accountReady === false) {
                  router.push("/welcome");
                  router.refresh();
                  return;
                }
                const destination = next.startsWith("/") && !next.startsWith("//") ? next : "/home";
                router.push(destination);
                router.refresh();
              })
              .catch((err: unknown) => {
                setWaiting(false);
                onErrorRef.current?.(err instanceof Error ? err.message : "Google sign-in failed.");
              });
          },
        });
        const width = Math.min(320, Math.max(240, host.current.clientWidth || 280));
        window.google.accounts.id.renderButton(host.current, {
          type: "standard",
          theme: "outline",
          size: "large",
          text: mode === "link" ? "continue_with" : "signin_with",
          shape: "rectangular",
          width,
          logo_alignment: "left",
        });
      } catch (err) {
        if (!cancelled) setProblem(err instanceof Error ? err.message : "Could not load Google sign-in.");
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [clientId, done, mode, next, router]);

  if (done && mode === "link") {
    return <p className="text-sm text-muted-foreground">Google is linked to this email.</p>;
  }

  const showFallback = !known || !clientId || Boolean(problem);

  return (
    <div className={mode === "session" ? "space-y-3" : "space-y-2"} aria-busy={waiting}>
      <p className="text-sm font-medium">{mode === "link" ? "Link Google" : "Continue with Google"}</p>
      {waiting && (
        <div role="status" aria-live="polite" className="flex items-center gap-3 rounded-2xl border border-border bg-card px-4 py-3 text-sm">
          <span className="size-4 shrink-0 animate-spin rounded-full border-2 border-foreground/15 border-t-foreground" aria-hidden />
          Signing you in with Google…
        </div>
      )}
      {problem && <p className="text-sm text-destructive">{problem}</p>}
      {showFallback && (
        <button
          type="button"
          className="inline-flex h-10 w-full max-w-[320px] items-center justify-center gap-3 rounded-md border border-foreground/15 bg-white px-3 text-sm text-foreground shadow-sm disabled:cursor-not-allowed disabled:opacity-50"
          disabled={!known}
          onClick={() => {
            if (!clientId) {
              const message = "Google sign-in is not set up on this server yet.";
              setProblem(message);
              onErrorRef.current?.(message);
            }
          }}
        >
          <GoogleMark />
          {known ? "Continue with Google" : "Checking Google"}
        </button>
      )}
      <div ref={host} className={showFallback || waiting ? "hidden" : "min-h-10 w-full max-w-[320px]"} />
    </div>
  );
}
