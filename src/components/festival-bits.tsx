"use client";

import { useEffect, useRef, useState } from "react";
import { useSantaAction } from "@/components/santa-actions";
import { Button } from "@/components/ui/button";
import { Textarea } from "@/components/ui/textarea";

type BurstProps = { particles: string[]; captions: string[]; children: React.ReactNode; className?: string; style?: React.CSSProperties };

/**
 * Tap anywhere on it and the festival's emoji fly out from your finger, with a joke underneath.
 * It is a toy, so it ignores people who ask for less motion (the joke still changes).
 */
export function Flourish({ particles, captions, children, className, style }: BurstProps) {
  const [caption, setCaption] = useState("");
  const [taps, setTaps] = useState(0);
  const [pieces, setPieces] = useState<{ id: number; x: number; y: number; glyph: string; dx: number; dy: number; rot: number }[]>([]);
  const next = useRef(0);

  function pop(event: React.MouseEvent<HTMLDivElement>) {
    // Buttons and links inside the hero keep doing their own job.
    if ((event.target as HTMLElement).closest("a,button,input,select,textarea,label")) return;
    const count = taps + 1;
    setTaps(count);
    setCaption(captions[(count - 1) % captions.length]);
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const made = Array.from({ length: 9 }, (_, i) => {
      next.current += 1;
      const angle = (-Math.PI / 2) + ((i / 8) - 0.5) * Math.PI * 1.4;
      const dist = 90 + ((i * 37) % 70);
      return {
        id: next.current,
        x: event.clientX,
        y: event.clientY,
        glyph: particles[(i + count) % particles.length],
        dx: Math.cos(angle) * dist,
        dy: Math.sin(angle) * dist + 40,
        rot: ((i * 61) % 200) - 100,
      };
    });
    setPieces((old) => [...old.slice(-30), ...made]);
    window.setTimeout(() => setPieces((old) => old.filter((p) => !made.some((m) => m.id === p.id))), 1200);
  }

  return (
    <div className={className} style={style} onClick={pop} role="presentation">
      {children}
      {pieces.map((p) => (
        <span key={p.id} className="burst" aria-hidden="true" style={{ left: p.x, top: p.y, fontSize: 22, ["--dx" as string]: `${p.dx}px`, ["--dy" as string]: `${p.dy}px`, ["--rot" as string]: `${p.rot}deg` }}>
          {p.glyph}
        </span>
      ))}
      <p className="mt-3 min-h-5 text-xs opacity-80" aria-live="polite">
        {caption || "Tap the card for a surprise."}
        {taps >= 7 && " (Okay, you really like tapping.)"}
      </p>
    </div>
  );
}

/** The four steps, lit as they are done: diyas at Diwali, hearts at Valentine's, whatever the festival uses. */
export function ProgressRow({ steps, done, glyph, community }: { steps: string[]; done: boolean[]; glyph: string; community?: { lit: number; total: number } | null }) {
  const lit = done.filter(Boolean).length;
  return (
    <div className="rounded-2xl border border-border bg-card p-4" data-testid="progress-row">
      <div className="flex items-center justify-between">
        <p className="kicker">Your progress</p>
        <p className="text-xs text-muted-foreground">{lit} of {steps.length} lit</p>
      </div>
      <ol className="mt-3 flex flex-wrap gap-x-5 gap-y-3">
        {steps.map((label, i) => (
          <li key={label} className="flex items-center gap-2 text-sm">
            <span className="light-step text-2xl leading-none" data-lit={done[i] ? "true" : "false"} aria-hidden="true">{glyph}</span>
            <span className={done[i] ? "font-medium" : "text-muted-foreground"}>
              {label}
              <span className="sr-only">{done[i] ? " (done)" : " (not yet)"}</span>
            </span>
          </li>
        ))}
      </ol>
      {community && community.total > 0 && (
        <div className="mt-4">
          <div className="h-2 overflow-hidden rounded-full bg-muted" role="progressbar" aria-valuemin={0} aria-valuemax={community.total} aria-valuenow={community.lit} aria-label="Everyone's progress">
            <div className="h-full rounded-full bg-primary transition-all" style={{ width: `${Math.round((community.lit / community.total) * 100)}%` }} />
          </div>
          <p className="mt-1.5 text-xs text-muted-foreground">{glyph} {community.lit} of {community.total} lit across the group</p>
        </div>
      )}
    </div>
  );
}

/** Counts down to the next 1 January, midnight on this device's clock. */
export function NewYearCountdown() {
  const [left, setLeft] = useState<number | null>(null);
  useEffect(() => {
    const target = () => {
      const now = new Date();
      return new Date(now.getFullYear() + 1, 0, 1).getTime();
    };
    const tick = () => setLeft(Math.max(0, target() - Date.now()));
    tick();
    const id = window.setInterval(tick, 1000);
    return () => window.clearInterval(id);
  }, []);
  if (left === null) return <p className="h-8" aria-hidden="true" />;
  const d = Math.floor(left / 86_400_000);
  const h = Math.floor((left % 86_400_000) / 3_600_000);
  const m = Math.floor((left % 3_600_000) / 60_000);
  const s = Math.floor((left % 60_000) / 1000);
  const pad = (n: number) => String(n).padStart(2, "0");
  return (
    <p className="font-mono text-lg tabular-nums" data-testid="countdown" aria-label={`${d} days ${h} hours ${m} minutes to midnight`}>
      🎆 {d}d {pad(h)}:{pad(m)}:{pad(s)} to midnight
    </p>
  );
}

/** What this person tells their giver: a wish, a resolution, a colour. Only the giver ever sees it. */
export function IntentBox({ code, label, hint, placeholder, initial }: { code: string; label: string; hint: string; placeholder: string; initial: string }) {
  const { act, busy } = useSantaAction(code);
  const [text, setText] = useState(initial);
  const changed = text.trim() !== initial.trim();
  return (
    <section className="space-y-2 rounded-2xl border border-border bg-card p-4">
      <p className="text-sm font-medium">{label}</p>
      <p className="text-xs text-muted-foreground">{hint}</p>
      <Textarea value={text} onChange={(e) => setText(e.target.value)} maxLength={140} rows={2} placeholder={placeholder} aria-label={label} />
      <div className="flex items-center justify-between">
        <span className="text-xs text-muted-foreground">{text.length}/140</span>
        <Button type="button" className="h-9 px-4" disabled={busy || !changed} onClick={() => act("intent", { text: text.trim() }, "Saved. Only your giver will see it.")}>
          Save
        </Button>
      </div>
    </section>
  );
}
