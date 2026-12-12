"use client";

import { useEffect, useState } from "react";
import { DEV_FESTIVAL_COOKIE, LOOK_COOKIE, type LookChoice } from "@/lib/look";
import { FESTIVALS } from "@/lib/festivals";

type Mode = "system" | "light" | "dark";
type Props = {
  festival: { id: string; name: string; emoji: string } | null;
  initialChoice: LookChoice;
  devTools: boolean;
  source: "auto" | "env" | "dev";
};

function applyMode(mode: Mode) {
  const root = document.documentElement;
  if (mode === "system") delete root.dataset.mode;
  else root.dataset.mode = mode;
  const dark = mode === "dark" || (mode === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
  root.classList.toggle("dark", dark);
}

const setCookie = (name: string, value: string, days = 365) => {
  document.cookie = `${name}=${value}; path=/; max-age=${days * 86400}; samesite=lax`;
};

/**
 * Look (Classic or the festival in season), mode (Auto, Light, Dark), and, for developers only, a festival
 * picker that previews any festival on any day. Everything is saved on this device.
 */
export function ThemeSwitcher({ festival, initialChoice, devTools, source }: Props) {
  const [choice, setChoice] = useState<LookChoice>(initialChoice);
  const [mode, setMode] = useState<Mode>("system");
  const [dev, setDev] = useState("auto");

  useEffect(() => {
    const saved = localStorage.getItem("uphaar_mode");
    setMode(saved === "light" || saved === "dark" ? saved : "system");
    const match = /(?:^|;\s*)uphaar_dev_festival=([a-z]+)/.exec(document.cookie);
    setDev(match?.[1] ?? "auto");
    // Follow the device while the choice is Auto.
    const query = window.matchMedia("(prefers-color-scheme: dark)");
    const onChange = () => {
      if (!localStorage.getItem("uphaar_mode")) applyMode("system");
    };
    query.addEventListener("change", onChange);
    return () => query.removeEventListener("change", onChange);
  }, []);

  function chooseLook(next: LookChoice) {
    setChoice(next);
    document.documentElement.dataset.look = next === "festive" && festival ? festival.id : "classic";
    setCookie(LOOK_COOKIE, next);
  }

  function chooseMode(next: Mode) {
    setMode(next);
    if (next === "system") localStorage.removeItem("uphaar_mode");
    else localStorage.setItem("uphaar_mode", next);
    applyMode(next);
  }

  function chooseDev(next: string) {
    setDev(next);
    if (next === "auto") setCookie(DEV_FESTIVAL_COOKIE, "auto", 0);
    else setCookie(DEV_FESTIVAL_COOKIE, next);
    // The festival changes the whole page (colours, header, copy), so the server draws it again.
    window.location.reload();
  }

  const pill = (active: boolean) =>
    `rounded-full px-3 py-1 text-xs font-medium transition-colors ${active ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:text-foreground"}`;

  return (
    <div className="flex flex-wrap items-center gap-x-5 gap-y-2" aria-label="Appearance">
      {festival && (
        <div role="group" aria-label="Look" className="inline-flex items-center gap-1 rounded-full border border-border bg-card p-1">
          <button type="button" className={pill(choice === "classic")} aria-pressed={choice === "classic"} onClick={() => chooseLook("classic")}>
            Classic
          </button>
          <button type="button" className={pill(choice === "festive")} aria-pressed={choice === "festive"} onClick={() => chooseLook("festive")}>
            {festival.emoji} {festival.name}
          </button>
        </div>
      )}
      <div role="group" aria-label="Mode" className="inline-flex items-center gap-1 rounded-full border border-border bg-card p-1">
        {(["system", "light", "dark"] as const).map((value) => (
          <button key={value} type="button" className={pill(mode === value)} aria-pressed={mode === value} onClick={() => chooseMode(value)}>
            {value === "system" ? "Auto" : value === "light" ? "Light" : "Dark"}
          </button>
        ))}
      </div>
      {devTools && (
        <label className="inline-flex items-center gap-2 rounded-full border border-dashed border-border bg-card px-3 py-1 text-xs">
          <span className="font-medium">Dev: festival</span>
          <select value={dev} onChange={(e) => chooseDev(e.target.value)} aria-label="Preview a festival" className="bg-transparent text-xs outline-none">
            <option value="auto">Calendar{source === "auto" ? " (now)" : ""}</option>
            <option value="none">Event Planner (none)</option>
            {FESTIVALS.map((f) => (
              <option key={f.id} value={f.id}>
                {f.emoji} {f.name}
              </option>
            ))}
          </select>
        </label>
      )}
    </div>
  );
}
