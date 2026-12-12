"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

/** Paste an event link or type its code to open it. */
export function PlannerOpenForm() {
  const router = useRouter();
  const [text, setText] = useState("");
  const [error, setError] = useState("");
  function go(event: React.FormEvent) {
    event.preventDefault();
    const fromLink = /\/(?:e|events)\/([A-Za-z0-9]{4,12})/.exec(text)?.[1];
    const code = (fromLink ?? text).toUpperCase().replace(/[^A-Z0-9]/g, "");
    if (code.length < 4) return setError("Enter the code, or paste the link you were sent.");
    router.push(`/e/${code}`);
  }
  return (
    <form onSubmit={go} className="space-y-2">
      <div className="flex gap-2">
        <Input value={text} onChange={(e) => setText(e.target.value)} placeholder="Code or link" aria-label="Event code or link" className="h-11 flex-1" autoComplete="off" />
        <Button type="submit" variant="outline" className="h-11 px-5">Open</Button>
      </div>
      {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
    </form>
  );
}
