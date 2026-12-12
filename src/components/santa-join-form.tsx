"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { api } from "@/lib/client";

/** Type a code to join. Used on the Santa page. */
export function SantaJoinForm() {
  const router = useRouter();
  const [code, setCode] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    const text = code.trim();
    if (!text) {
      setError("Enter the code you were sent.");
      return;
    }
    setPending(true);
    setError("");
    try {
      const result = await api<{ code: string }>(`/api/santa/${encodeURIComponent(text)}/join`, { method: "POST", body: "{}" });
      router.push(`/s/${result.code}`);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not join.");
      setPending(false);
    }
  }

  return (
    <form onSubmit={submit} className="space-y-2">
      <div className="flex gap-2">
        <Input
          value={code}
          onChange={(event) => setCode(event.target.value.toUpperCase())}
          placeholder="CODE"
          aria-label="Join code"
          maxLength={12}
          autoComplete="off"
          className="h-11 flex-1 bg-card/90 text-lg font-semibold tracking-[0.3em] text-foreground uppercase"
        />
        <Button type="submit" disabled={pending} className="santa-gold-button h-11 px-5">
          {pending ? "Joining…" : "Join"}
        </Button>
      </div>
      {error && <p className="text-sm text-[color-mix(in_oklch,var(--gold),white_35%)]" role="alert">{error}</p>}
    </form>
  );
}
