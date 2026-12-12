"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { FestivalMark } from "@/components/festival-mark";
import type { Festival } from "@/lib/festivals";
import { api } from "@/lib/client";

export function SantaCreateForm({ festival }: { festival: Festival }) {
  const router = useRouter();
  // One key per form, so a double tap or a retry after a lost response makes a single event.
  const [idempotencyKey] = useState(() => (typeof crypto !== "undefined" && "randomUUID" in crypto ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(36).slice(2)));
  const [title, setTitle] = useState("");
  const [budget, setBudget] = useState("");
  const [exchangeAt, setExchangeAt] = useState("");
  const [note, setNote] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (title.trim().length < 3) {
      setError("Give the event a name, like “Office Santa 2026”.");
      return;
    }
    const amount = budget.trim() ? Number(budget) : null;
    if (amount !== null && (!Number.isInteger(amount) || amount < 10)) {
      setError("Budget is a whole number of rupees, at least 10.");
      return;
    }
    setPending(true);
    setError("");
    try {
      const result = await api<{ code: string }>("/api/santa", {
        method: "POST",
        headers: { "idempotency-key": idempotencyKey },
        body: JSON.stringify({ title: title.trim(), note: note.trim(), budgetRupees: amount, exchangeAt: exchangeAt || null, kind: festival.id }),
      });
      router.push(`/s/${result.code}`);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not create that.");
      setPending(false);
    }
  }

  return (
    <form onSubmit={submit} className="mx-auto max-w-xl space-y-6">
      <div className="space-y-3 text-center">
        <span className="mx-auto block w-fit"><FestivalMark festival={festival} size={72} /></span>
        <h1 className="text-5xl">Plan the {festival.copy.event}</h1>
        <p className="text-sm leading-6 text-muted-foreground">
          You will get a code and a link to share. When everyone has joined, you draw the names.
        </p>
      </div>
      <div className="space-y-2">
        <Label htmlFor="santa-title">Event name</Label>
        <Input id="santa-title" value={title} onChange={(e) => setTitle(e.target.value)} className="h-11" maxLength={80} />
      </div>
      <div className="grid gap-5 sm:grid-cols-2">
        <div className="space-y-2">
          <Label htmlFor="santa-budget">Budget per gift in rupees (₹), optional</Label>
          <Input id="santa-budget" inputMode="numeric" value={budget} onChange={(e) => setBudget(e.target.value.replace(/\D/g, ""))} className="h-11" />
        </div>
        <div className="space-y-2">
          <Label htmlFor="santa-date">Exchange date, optional</Label>
          <Input id="santa-date" type="date" value={exchangeAt} onChange={(e) => setExchangeAt(e.target.value)} className="h-11" />
          <p className="text-xs text-muted-foreground">Everyone’s {festival.copy.giver} is revealed automatically on this day.</p>
        </div>
      </div>
      <div className="space-y-2">
        <Label htmlFor="santa-note">A note for everyone, optional</Label>
        <Textarea id="santa-note" value={note} onChange={(e) => setNote(e.target.value)} maxLength={280} rows={3} placeholder="Bring it wrapped. Keep it fun." />
      </div>
      {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
      <Button type="submit" disabled={pending} className="h-11 w-full text-base">
        {pending ? "Creating…" : "Create event"}
      </Button>
    </form>
  );
}
