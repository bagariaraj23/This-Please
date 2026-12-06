"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { api } from "@/lib/client";
import { passwordError } from "@/lib/password-policy";

export function CompleteAccount({
  displayName,
  handle,
}: {
  displayName: string;
  handle: string;
}) {
  const router = useRouter();
  const [name, setName] = useState(displayName);
  const [pageName, setPageName] = useState(handle);
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (name.trim().length < 2) {
      setError("Name must be at least 2 characters.");
      return;
    }
    if (pageName.trim().length < 2) {
      setError("Choose a name for your page.");
      return;
    }
    const passwordProblem = passwordError(password);
    if (passwordProblem) {
      setError(passwordProblem);
      return;
    }
    if (password !== confirm) {
      setError("Those passwords do not match.");
      return;
    }
    setPending(true);
    setError("");
    try {
      await api("/api/auth/complete-account", {
        method: "POST",
        body: JSON.stringify({ displayName: name.trim(), handle: pageName.trim(), password }),
      });
      router.push("/home");
      router.refresh();
    } catch (err) {
      setPending(false);
      setError(err instanceof Error ? err.message : "Could not finish the account.");
    }
  }

  return (
    <form onSubmit={submit} className="mx-auto max-w-md space-y-4 px-5 pb-20" aria-busy={pending}>
      <div>
        <p className="kicker">Your account</p>
        <h1 className="mt-2 text-4xl">Finish the account</h1>
        <p className="mt-2 text-sm text-muted-foreground">
          Google opened the account. Choose the name on your page, and a password, so you can also sign in with email.
        </p>
      </div>
      <div className="space-y-1.5">
        <Label htmlFor="complete-name">Your name</Label>
        <Input id="complete-name" value={name} onChange={(event) => setName(event.target.value)} required disabled={pending} className="h-10" />
      </div>
      <div className="space-y-1.5">
        <Label htmlFor="complete-handle">Page name</Label>
        <Input id="complete-handle" value={pageName} onChange={(event) => setPageName(event.target.value)} required disabled={pending} className="h-10" />
        <p className="text-xs text-muted-foreground">This becomes /u/your-name. Letters and numbers.</p>
      </div>
      <div className="space-y-1.5">
        <Label htmlFor="complete-password">Password</Label>
        <div className="flex gap-2">
          <Input
            id="complete-password"
            type={showPassword ? "text" : "password"}
            autoComplete="new-password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            required
            disabled={pending}
            className="h-10"
          />
          <Button type="button" variant="outline" className="h-10" onClick={() => setShowPassword((value) => !value)}>
            {showPassword ? "Hide" : "Show"}
          </Button>
        </div>
        <p className="text-xs text-muted-foreground">At least 8 characters, with upper and lower case and a number.</p>
      </div>
      <div className="space-y-1.5">
        <Label htmlFor="complete-confirm">Confirm password</Label>
        <Input
          id="complete-confirm"
          type={showPassword ? "text" : "password"}
          autoComplete="new-password"
          value={confirm}
          onChange={(event) => setConfirm(event.target.value)}
          required
          disabled={pending}
          className="h-10"
        />
      </div>
      {pending && (
        <div role="status" aria-live="polite" className="flex items-center gap-3 rounded-2xl border border-border bg-card px-4 py-3 text-sm">
          <span className="size-4 shrink-0 animate-spin rounded-full border-2 border-foreground/15 border-t-foreground" aria-hidden />
          Finishing your account…
        </div>
      )}
      {error && <p className="text-sm text-destructive">{error}</p>}
      <div className="flex flex-wrap items-center gap-3">
        <Button type="submit" disabled={pending} className="h-10 px-4">
          {pending ? "Finishing…" : "Finish account"}
        </Button>
        <button
          type="button"
          className="text-sm text-muted-foreground underline-offset-4 hover:underline"
          onClick={() => {
            void api("/api/auth/logout", { method: "POST" }).finally(() => {
              router.push("/login");
              router.refresh();
            });
          }}
        >
          Sign out
        </button>
      </div>
    </form>
  );
}
