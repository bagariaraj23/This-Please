"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { api } from "@/lib/client";

export function SantaJoinButton({ code }: { code: string }) {
  const router = useRouter();
  const [pending, setPending] = useState(false);
  const [error, setError] = useState("");
  return (
    <div className="space-y-2">
      <Button
        type="button"
        className="santa-gold-button h-11 px-7"
        disabled={pending}
        onClick={async () => {
          setPending(true);
          setError("");
          try {
            await api(`/api/santa/${encodeURIComponent(code)}/join`, { method: "POST", body: "{}" });
            router.refresh();
          } catch (err) {
            setError(err instanceof Error ? err.message : "Could not join.");
            setPending(false);
          }
        }}
      >
        {pending ? "Joining…" : "Join the event"}
      </Button>
      {error && <p className="text-sm text-[color-mix(in_oklch,var(--gold),white_35%)]" role="alert">{error}</p>}
    </div>
  );
}
