"use client";

import { useEffect, useState } from "react";
import { LOOK_COOKIE, type Look } from "@/lib/look";

type Mode = "system" | "light" | "dark";

function applyMode(mode: Mode) {
  const root = document.documentElement;
  if (mode === "system") delete root.dataset.mode;
  else root.dataset.mode = mode;
  const dark = mode === "dark" || (mode === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
  root.classList.toggle("dark", dark);
}

/** Look (Classic or Christmas) and mode (Auto, Light, Dark). Saved on this device. */
export function ThemeSwitcher({ initialLook }: { initialLook: Look }) {
  const [look, setLook] = useState<Look>(initialLook);
  const [mode, setMode] = useState<Mode>("system");

  useEffect(() => {
    const saved = localStorage.getItem("uphaar_mode");
    const next: Mode = saved === "light" || saved === "dark" ? saved : "system";
    setMode(next);
    // Follow the device while the choice is Auto.
    const query = window.matchMedia("(prefers-color-scheme: dark)");
    const onChange = () => {
      if (!localStorage.getItem("uphaar_mode")) applyMode("system");
    };
    query.addEventListener("change", onChange);
    return () => query.removeEventListener("change", onChange);
  }, []);

  function chooseLook(next: Look) {
    setLook(next);
    document.documentElement.dataset.look = next;
    document.cookie = `${LOOK_COOKIE}=${next}; path=/; max-age=31536000; samesite=lax`;
  }

  function chooseMode(next: Mode) {
    setMode(next);
    if (next === "system") localStorage.removeItem("uphaar_mode");
    else localStorage.setItem("uphaar_mode", next);
    applyMode(next);
  }

  const pill = (active: boolean) =>
    `rounded-full px-3 py-1 text-xs font-medium transition-colors ${active ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:text-foreground"}`;

  return (
    <div className="flex flex-wrap items-center gap-x-5 gap-y-2" aria-label="Appearance">
      <div role="group" aria-label="Look" className="inline-flex items-center gap-1 rounded-full border border-border bg-card p-1">
        <button type="button" className={pill(look === "classic")} aria-pressed={look === "classic"} onClick={() => chooseLook("classic")}>
          Classic
        </button>
        <button type="button" className={pill(look === "christmas")} aria-pressed={look === "christmas"} onClick={() => chooseLook("christmas")}>
          Christmas
        </button>
      </div>
      <div role="group" aria-label="Mode" className="inline-flex items-center gap-1 rounded-full border border-border bg-card p-1">
        {(["system", "light", "dark"] as const).map((value) => (
          <button key={value} type="button" className={pill(mode === value)} aria-pressed={mode === value} onClick={() => chooseMode(value)}>
            {value === "system" ? "Auto" : value === "light" ? "Light" : "Dark"}
          </button>
        ))}
      </div>
    </div>
  );
}
