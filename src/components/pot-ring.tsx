"use client";

import { useEffect, useState } from "react";
import { formatInr } from "@/lib/money";

export function PotRing({
  totalPaise,
  targetPaise,
  count,
}: {
  totalPaise: number;
  targetPaise: number | null;
  count: number;
}) {
  const goal = targetPaise && targetPaise > 0 ? targetPaise : Math.max(totalPaise, 100);
  const ratio = Math.max(0, Math.min(1, totalPaise / goal));
  const radius = 54;
  const circumference = 2 * Math.PI * radius;
  const [drawn, setDrawn] = useState(false);
  const met = Boolean(targetPaise && targetPaise > 0 && totalPaise >= targetPaise);

  useEffect(() => {
    const frame = requestAnimationFrame(() => setDrawn(true));
    return () => cancelAnimationFrame(frame);
  }, [totalPaise, targetPaise]);

  const offset = drawn ? circumference * (1 - ratio) : circumference;

  return (
    <div className="flex items-center gap-5">
      <svg width="140" height="140" viewBox="0 0 140 140" aria-hidden>
        <circle cx="70" cy="70" r={radius} fill="none" style={{ stroke: "var(--ring-track)" }} strokeWidth="8" />
        <circle
          className="pot-ring"
          cx="70"
          cy="70"
          r={radius}
          fill="none"
          style={{ stroke: "var(--primary)" }}
          strokeWidth="8"
          strokeLinecap="round"
          strokeDasharray={circumference}
          strokeDashoffset={offset}
          transform="rotate(-90 70 70)"
        />
      </svg>
      <div>
        <p className={`display text-3xl ${met ? "pot-met" : ""}`}>{formatInr(totalPaise)}</p>
        <p className="text-sm text-muted-foreground">
          {count} chip-in{count === 1 ? "" : "s"}
          {targetPaise ? ` · aiming for ${formatInr(targetPaise)}` : ""}
        </p>
        <p className="mt-1 text-xs text-muted-foreground">
          {met ? "The aim is met. Names still stay off this ring." : "Names and amounts stay off this ring."}
        </p>
      </div>
    </div>
  );
}
