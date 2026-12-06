"use client";

import { useRouter } from "next/navigation";
import { useState, useTransition } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

export function PeopleSearch({ query }: { query: string }) {
  const router = useRouter();
  const [value, setValue] = useState(query);
  const [pending, startTransition] = useTransition();

  return (
    <form
      className="mt-6 max-w-md"
      aria-busy={pending}
      onSubmit={(event) => {
        event.preventDefault();
        const next = value.trim();
        startTransition(() => {
          router.push(next ? `/people?q=${encodeURIComponent(next)}` : "/people");
        });
      }}
    >
      <div className="flex gap-2">
        <Input
          value={value}
          onChange={(event) => setValue(event.target.value)}
          placeholder="A name, a city, or something they like"
          className="h-10"
          aria-label="Find a person"
          disabled={pending}
        />
        <Button type="submit" variant="outline" className="h-10" disabled={pending}>
          {pending ? "Finding…" : "Find"}
        </Button>
      </div>
      {pending && (
        <p role="status" aria-live="polite" className="mt-3 flex items-center gap-2 text-sm text-muted-foreground">
          <span className="size-3.5 shrink-0 animate-spin rounded-full border-2 border-foreground/15 border-t-foreground" aria-hidden />
          Looking through pages…
        </p>
      )}
    </form>
  );
}
