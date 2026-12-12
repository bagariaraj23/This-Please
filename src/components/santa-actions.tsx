"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { Toast } from "@/components/ui/toast";
import { api } from "@/lib/client";

/** Runs a Secret Santa action, then refreshes the page. Shows what the server said when it refuses. */
export function useSantaAction(code: string) {
  const router = useRouter();
  const toast = Toast.useToastManager();
  const [busy, setBusy] = useState(false);

  async function act(path: string, body: Record<string, unknown> = {}, done?: string) {
    setBusy(true);
    try {
      await api(`/api/santa/${encodeURIComponent(code)}/${path}`, { method: "POST", body: JSON.stringify(body) });
      if (done) toast.add({ title: done });
      router.refresh();
      return true;
    } catch (err) {
      toast.add({ title: err instanceof Error ? err.message : "Something went wrong." });
      return false;
    } finally {
      setBusy(false);
    }
  }

  return { act, busy, toast, router };
}
