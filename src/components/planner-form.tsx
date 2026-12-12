"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { api } from "@/lib/client";
import { PLANNER } from "@/lib/festivals";
import { toLocalInput } from "@/lib/planner-time";

export type PlannerFormInitial = {
  code?: string;
  kind: string;
  title: string;
  startsAt: string;
  endsAt: string;
  venue: string;
  description: string;
  capacity: string;
  dressCode: string;
  showGuestList: boolean;
  giftListCode: string;
};

const blank: PlannerFormInitial = { kind: "OTHER", title: "", startsAt: "", endsAt: "", venue: "", description: "", capacity: "", dressCode: "", showGuestList: true, giftListCode: "" };

export function PlannerForm({ initial, giftLists }: { initial?: PlannerFormInitial; giftLists: { code: string; title: string }[] }) {
  const router = useRouter();
  const editing = Boolean(initial?.code);
  // Times arrive as ISO strings and are shown on the viewer's own clock, which only the browser knows.
  const [f, setF] = useState<PlannerFormInitial>(initial ? { ...initial, startsAt: "", endsAt: "" } : blank);
  useEffect(() => {
    if (initial) setF((old) => ({ ...old, startsAt: toLocalInput(initial.startsAt), endsAt: toLocalInput(initial.endsAt) }));
  }, [initial]);
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);
  // One key per form, so a double tap or a retry after a lost response makes a single event.
  const [key] = useState(() => (typeof crypto !== "undefined" && "randomUUID" in crypto ? crypto.randomUUID() : `k${Date.now()}${Math.random().toString(36).slice(2)}`));
  const set = <K extends keyof PlannerFormInitial>(name: K, value: PlannerFormInitial[K]) => setF((old) => ({ ...old, [name]: value }));
  const kind = PLANNER.kinds.find((k) => k.id === f.kind) ?? PLANNER.kinds[PLANNER.kinds.length - 1];

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (f.title.trim().length < 3) return setError("Give the event a name, like “Asha’s 30th”.");
    if (!f.startsAt) return setError("Pick when it starts.");
    const capacity = f.capacity.trim() ? Number(f.capacity) : null;
    if (capacity !== null && (!Number.isInteger(capacity) || capacity < 1)) return setError("Capacity is a whole number of people.");
    setPending(true);
    setError("");
    const body = {
      title: f.title.trim(),
      kind: f.kind,
      startsAt: new Date(f.startsAt).toISOString(),
      endsAt: f.endsAt ? new Date(f.endsAt).toISOString() : null,
      venue: f.venue.trim(),
      description: f.description.trim(),
      capacity,
      dressCode: f.dressCode.trim(),
      showGuestList: f.showGuestList,
      giftListCode: f.giftListCode,
    };
    try {
      if (editing) {
        await api(`/api/planner/${initial!.code}`, { method: "PATCH", body: JSON.stringify(body) });
        router.push(`/e/${initial!.code}`);
      } else {
        const result = await api<{ code: string }>("/api/planner", { method: "POST", headers: { "idempotency-key": key }, body: JSON.stringify(body) });
        router.push(`/e/${result.code}`);
      }
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not save that.");
      setPending(false);
    }
  }

  return (
    <form onSubmit={submit} className="mx-auto max-w-2xl space-y-7">
      <div className="space-y-2 text-center">
        <p className="kicker">{editing ? "Edit event" : "Event Planner"}</p>
        <h1 className="text-5xl">{editing ? "Change the plan" : "Plan an event"}</h1>
        <p className="text-sm leading-6 text-muted-foreground">{kind.emoji} {kind.tagline}</p>
      </div>

      <fieldset className="space-y-2">
        <legend className="text-sm font-medium">What kind of event?</legend>
        <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
          {PLANNER.kinds.map((k) => (
            <button
              key={k.id}
              type="button"
              aria-pressed={f.kind === k.id}
              onClick={() => set("kind", k.id)}
              className={`rounded-2xl border p-3 text-left text-sm transition-colors ${f.kind === k.id ? "border-primary bg-[color-mix(in_oklch,var(--primary)_10%,var(--card))]" : "border-border bg-card hover:bg-muted"}`}
            >
              <span className="block text-2xl" aria-hidden="true">{k.emoji}</span>
              <span className="mt-1 block font-medium">{k.label}</span>
            </button>
          ))}
        </div>
      </fieldset>

      <div className="space-y-2">
        <Label htmlFor="pl-title">Event name</Label>
        <Input id="pl-title" value={f.title} onChange={(e) => set("title", e.target.value)} className="h-11" maxLength={80} />
      </div>
      <div className="grid gap-5 sm:grid-cols-2">
        <div className="space-y-2">
          <Label htmlFor="pl-start">Starts</Label>
          <Input id="pl-start" type="datetime-local" value={f.startsAt} onChange={(e) => set("startsAt", e.target.value)} className="h-11" />
        </div>
        <div className="space-y-2">
          <Label htmlFor="pl-end">Ends, optional</Label>
          <Input id="pl-end" type="datetime-local" value={f.endsAt} onChange={(e) => set("endsAt", e.target.value)} className="h-11" />
        </div>
      </div>
      <div className="space-y-2">
        <Label htmlFor="pl-venue">Where, optional</Label>
        <Input id="pl-venue" value={f.venue} onChange={(e) => set("venue", e.target.value)} className="h-11" maxLength={160} placeholder="Terrace, 12 MG Road, Pune" />
      </div>
      <div className="space-y-2">
        <Label htmlFor="pl-desc">About the event, optional</Label>
        <Textarea id="pl-desc" value={f.description} onChange={(e) => set("description", e.target.value)} maxLength={1000} rows={4} placeholder="Bring snacks. Parking is behind the building." />
      </div>
      <div className="grid gap-5 sm:grid-cols-2">
        <div className="space-y-2">
          <Label htmlFor="pl-cap">Capacity, optional</Label>
          <Input id="pl-cap" inputMode="numeric" value={f.capacity} onChange={(e) => set("capacity", e.target.value.replace(/\D/g, ""))} className="h-11" placeholder="No limit" />
          <p className="text-xs text-muted-foreground">Counts guests and their plus-ones. When it is full, RSVPs are closed.</p>
        </div>
        <div className="space-y-2">
          <Label htmlFor="pl-dress">Dress code, optional</Label>
          <Input id="pl-dress" value={f.dressCode} onChange={(e) => set("dressCode", e.target.value)} className="h-11" maxLength={80} placeholder="Smart casual" />
        </div>
      </div>
      {giftLists.length > 0 && (
        <div className="space-y-2">
          <Label htmlFor="pl-gift">Attach a gift list, optional</Label>
          <select id="pl-gift" value={f.giftListCode} onChange={(e) => set("giftListCode", e.target.value)} className="h-11 w-full rounded-lg border border-input bg-card px-3 text-sm">
            <option value="">None</option>
            {giftLists.map((g) => <option key={g.code} value={g.code}>{g.title}</option>)}
          </select>
          <p className="text-xs text-muted-foreground">Guests see it on the event page, so gifts and the party stay in one place.</p>
        </div>
      )}
      <label className="flex items-start gap-3 text-sm">
        <input type="checkbox" checked={f.showGuestList} onChange={(e) => set("showGuestList", e.target.checked)} className="mt-1" />
        <span>
          <span className="font-medium">Guests can see who is coming</span>
          <span className="block text-xs text-muted-foreground">Turn this off and only you see the list. Everyone still sees the totals.</span>
        </span>
      </label>
      {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
      <Button type="submit" disabled={pending} className="h-11 w-full text-base">
        {pending ? "Saving…" : editing ? "Save changes" : "Create event"}
      </Button>
    </form>
  );
}
