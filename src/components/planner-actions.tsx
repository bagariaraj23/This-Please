"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { Toast } from "@/components/ui/toast";
import { api } from "@/lib/client";

/** Runs an Event Planner action, then refreshes the page. Shows what the server said when it refuses. */
export function usePlannerAction(code: string) {
  const router = useRouter();
  const toast = Toast.useToastManager();
  const [busy, setBusy] = useState(false);

  async function act(path: string, init: { method?: string; body?: Record<string, unknown> } = {}, done?: string) {
    setBusy(true);
    try {
      await api(`/api/planner/${encodeURIComponent(code)}${path ? `/${path}` : ""}`, {
        method: init.method ?? "POST",
        body: init.method === "DELETE" ? undefined : JSON.stringify(init.body ?? {}),
      });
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
