"use client";

import { useEffect, useState } from "react";

const inIndia = new Intl.DateTimeFormat("en-IN", { weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit", timeZone: "Asia/Kolkata" });

/** A date and time in the viewer's own time zone. The first paint (server and browser alike) uses India time, so nothing mismatches. */
export function LocalTime({ iso, long = false }: { iso: string; long?: boolean }) {
  const date = new Date(iso);
  const [text, setText] = useState(() => inIndia.format(date));
  useEffect(() => {
    setText(
      new Intl.DateTimeFormat(undefined, long
        ? { weekday: "long", day: "numeric", month: "long", year: "numeric", hour: "numeric", minute: "2-digit" }
        : { weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit" }).format(date),
    );
  }, [iso, long]); // eslint-disable-line react-hooks/exhaustive-deps
  return <time dateTime={iso} suppressHydrationWarning>{text}</time>;
}
