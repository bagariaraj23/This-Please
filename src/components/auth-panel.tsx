"use client";

import { useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { GoogleSignIn } from "@/components/google-sign-in";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { api } from "@/lib/client";
import { passwordError } from "@/lib/password-policy";
import { safeNext } from "@/lib/safe-next";

export function AuthPanel({ mode = "login" }: { mode?: "login" | "signup" }) {
  const router = useRouter();
  const params = useSearchParams();
  const next = safeNext(params.get("next"));
  const [signingUp, setSigningUp] = useState(mode === "signup");
  const [displayName, setDisplayName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  function switchMode() {
    setSigningUp((value) => !value);
    setDisplayName("");
    setEmail("");
    setPassword("");
    setShowPassword(false);
    setError("");
  }

  function clearError() {
    if (error) setError("");
  }

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    const identifier = email.trim();
    if (!identifier) {
      setError(signingUp ? "Enter your email." : "Enter your email or the name on your account.");
      return;
    }
    if (signingUp) {
      if (displayName.trim().length < 2) {
        setError("Name must be at least 2 characters.");
        return;
      }
      if (!identifier.includes("@")) {
        setError("Enter a valid email.");
        return;
      }
      const passwordProblem = passwordError(password);
      if (passwordProblem) {
        setError(passwordProblem);
        return;
      }
    } else if (!password) {
      setError("Enter your password.");
      return;
    }

    setPending(true);
    setError("");
    try {
      await api(signingUp ? "/api/auth/signup" : "/api/auth/login", {
        method: "POST",
        body: JSON.stringify(
          signingUp
            ? { displayName: displayName.trim(), email: identifier, password }
            : { email: identifier, password },
        ),
      });
      router.push(next);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not sign in.");
    } finally {
      setPending(false);
    }
  }

  return (
    <div className="grid gap-8 md:grid-cols-[1.1fr_0.9fr]">
      <form key={signingUp ? "signup" : "login"} onSubmit={submit} className="space-y-4" autoComplete={signingUp ? "off" : "on"}>
        <div>
          <h1 className="text-4xl">{signingUp ? "Create an account" : "Sign in"}</h1>
          <p className="mt-2 text-sm text-muted-foreground">
            {signingUp
              ? "The same account works on the website and the phone."
              : "Use the email you signed up with, or the name on the account."}
          </p>
        </div>
        <GoogleSignIn next={next} onError={setError} />
        <div className="flex items-center gap-3 text-xs uppercase tracking-[0.14em] text-muted-foreground">
          <span className="h-px flex-1 bg-foreground/10" />
          or use email
          <span className="h-px flex-1 bg-foreground/10" />
        </div>
        {signingUp && (
          <div className="space-y-1.5">
            <Label htmlFor="signup-name">Your name</Label>
            <Input
              id="signup-name"
              name="signup-name"
              autoComplete="name"
              value={displayName}
              onChange={(event) => {
                setDisplayName(event.target.value);
                clearError();
              }}
              required
              className="h-10"
            />
          </div>
        )}
        <div className="space-y-1.5">
          <Label htmlFor="account">{signingUp ? "Email" : "Email or name"}</Label>
          <Input
            id="account"
            name={signingUp ? "signup-email" : "username"}
            type={signingUp ? "email" : "text"}
            autoComplete={signingUp ? "off" : "username"}
            value={email}
            onChange={(event) => {
              setEmail(event.target.value);
              clearError();
            }}
            required
            className="h-10"
          />
        </div>
        <div className="space-y-1.5">
          <Label htmlFor="password">Password</Label>
          <div className="flex gap-2">
            <Input
              id="password"
              name={signingUp ? "new-password" : "password"}
              type={showPassword ? "text" : "password"}
              autoComplete={signingUp ? "new-password" : "current-password"}
              value={password}
              onChange={(event) => {
                setPassword(event.target.value);
                clearError();
              }}
              required
              minLength={signingUp ? 8 : 1}
              className="h-10"
            />
            <Button type="button" variant="outline" className="h-10" onClick={() => setShowPassword((value) => !value)}>
              {showPassword ? "Hide" : "Show"}
            </Button>
          </div>
          {signingUp && (
            <p className="text-xs text-muted-foreground">At least 8 characters, with upper and lower case and a number.</p>
          )}
        </div>
        {error && (
          <div className="flex items-start justify-between gap-3 rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive">
            <p>{error}</p>
            <button type="button" className="text-xs underline" onClick={() => setError("")}>
              Dismiss
            </button>
          </div>
        )}
        <div className="flex flex-wrap items-center gap-3">
          <Button type="submit" disabled={pending} className="h-10 px-4">
            {pending ? "One moment" : signingUp ? "Create account" : "Sign in"}
          </Button>
          <button
            type="button"
            className="text-sm text-muted-foreground underline-offset-4 hover:underline"
            onClick={switchMode}
          >
            {signingUp ? "I already have an account" : "I need a new account"}
          </button>
        </div>
      </form>
      <aside className="border border-foreground/10 bg-card/70 px-5 py-6">
        <p className="kicker">A list, then a link</p>
        <ol className="mt-4 space-y-4 text-sm leading-6">
          <li>Start a list for someone, a swap, or a fund.</li>
          <li>Paste a shop link. The product, photo, and price land on the list.</li>
          <li>Someone claims it. Everyone else sees that it is taken.</li>
        </ol>
      </aside>
    </div>
  );
}
