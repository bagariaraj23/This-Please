"use client";

import Link from "next/link";
import { useEffect, useMemo, useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { Portrait } from "@/components/portrait";
import { FestivalMark } from "@/components/festival-mark";
import { Flourish, IntentBox, NewYearCountdown, ProgressRow } from "@/components/festival-bits";
import { OpenInApp } from "@/components/open-in-app";
import { useSantaAction } from "@/components/santa-actions";
import { api } from "@/lib/client";
import { formatInr } from "@/lib/money";
import { countdownText, inviteMessage, santaStatusLabel, shortDate } from "@/lib/santa-copy";
import type { SantaView } from "@/lib/santa";

type Member = { handle: string; displayName: string; hasAvatar: boolean; status: string; isOrganizer: boolean; isMe: boolean; team: string };
type Person = { handle: string; displayName: string; hasAvatar: boolean };
type Full = Extract<SantaView, { preview: false }>;

const cap = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);
const avatar = (p: { handle: string; hasAvatar: boolean }) => (p.hasAvatar ? `/api/users/${p.handle}/avatar` : "");

function Pill({ children, tone }: { children: React.ReactNode; tone?: "quiet" | "sage" }) {
  return <span className={`santa-pill ${tone ?? ""}`}>{children}</span>;
}

function Confetti() {
  const pieces = useMemo(() => {
    const colors = ["#d93a44", "#f2c75c", "#1b8a5a", "#ffffff", "#5ba8e8"];
    return Array.from({ length: 56 }, (_, i) => {
      const angle = -Math.PI / 2 + ((i * 37) % 100) / 100 * Math.PI * 1.5 - Math.PI * 0.75 + Math.PI / 2;
      const dist = 180 + ((i * 53) % 100) * 3.2;
      return {
        color: colors[i % colors.length],
        dx: Math.cos(angle) * dist,
        dy: Math.sin(angle) * dist + 220,
        rot: ((i * 71) % 720) - 360,
        delay: (i % 7) * 20,
      };
    });
  }, []);
  return (
    <>
      {pieces.map((p, i) => (
        <span
          key={i}
          className="confetti"
          aria-hidden="true"
          style={{ background: p.color, animationDelay: `${p.delay}ms`, ["--dx" as string]: `${p.dx}px`, ["--dy" as string]: `${p.dy}px`, ["--rot" as string]: `${p.rot}deg` }}
        />
      ))}
    </>
  );
}

function GiftBox({ onOpened, title }: { onOpened: () => void; title: string }) {
  const [state, setState] = useState<"idle" | "shaking" | "opening">("idle");
  function open() {
    if (state !== "idle") return;
    const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (still) {
      onOpened();
      return;
    }
    setState("shaking");
    window.setTimeout(() => setState("opening"), 700);
    window.setTimeout(onOpened, 1500);
  }
  return (
    <div className="space-y-5 py-4 text-center">
      <div>
        <h2 className="text-3xl">{title}</h2>
        <p className="mt-1 text-sm text-muted-foreground">Click the gift to open it</p>
      </div>
      <button type="button" aria-label="Open your gift" onClick={open} className={`giftbox ${state === "shaking" ? "shaking" : ""} ${state === "opening" ? "opening" : ""}`}>
        <svg viewBox="0 0 160 160" width="100%" height="100%" aria-hidden="true">
          <rect x="22" y="76" width="116" height="70" rx="10" fill="#c8313a" />
          <rect x="72" y="76" width="16" height="70" fill="#f2c75c" />
          <g className="lid">
            <rect x="14" y="56" width="132" height="26" rx="9" fill="#e04650" />
            <rect x="72" y="56" width="16" height="26" fill="#f2c75c" />
            <ellipse cx="62" cy="48" rx="20" ry="14" fill="#f7d77e" />
            <ellipse cx="98" cy="48" rx="20" ry="14" fill="#f7d77e" />
            <circle cx="80" cy="52" r="9" fill="#f2c75c" />
          </g>
        </svg>
      </button>
      {state !== "idle" && <Confetti />}
    </div>
  );
}

function Facts({ g }: { g: NonNullable<Full["giftee"]> }) {
  const rows: [string, string][] = [
    ["Likes", g.likes],
    ["Please don’t get", g.dislikes],
    ["Sizes", g.sizes],
    ["A good gift", g.giftNote],
    ["About", g.bio],
  ];
  return (
    <>
      {rows
        .filter(([, v]) => v.trim())
        .map(([label, value]) => (
          <div key={label} className="space-y-1">
            <p className="kicker">{label}</p>
            <p className="text-sm leading-6">{value}</p>
          </div>
        ))}
    </>
  );
}

export function SantaBoard({ view }: { view: Full }) {
  const { act, busy, toast, router } = useSantaAction(view.code);
  const t = view.variant.copy;
  const v = view.variant;
  const glyph = v.emoji;
  const [opened, setOpened] = useState(false);
  const [origin, setOrigin] = useState("");
  const [handle, setHandle] = useState("");
  const [suggestions, setSuggestions] = useState<Person[]>([]);
  const [clue, setClue] = useState("");
  const [guess, setGuess] = useState("");
  const [confirm, setConfirm] = useState<null | { title: string; body: string; action: string; run: () => Promise<unknown> }>(null);
  const [confetti, setConfetti] = useState(false);

  const members = view.members as Member[];
  const joined = members.filter((m) => m.status === "JOINED");
  const need = view.minPeople - joined.length;
  const link = origin ? `${origin}/s/${view.code}` : "";

  useEffect(() => {
    setOrigin(window.location.origin);
    setOpened(localStorage.getItem(`santa_opened_${view.code}`) === "1");
    if (view.status === "REVEALED" && !localStorage.getItem(`santa_confetti_${view.code}`)) {
      localStorage.setItem(`santa_confetti_${view.code}`, "1");
      setConfetti(true);
      window.setTimeout(() => setConfetti(false), 2200);
    }
  }, [view.code, view.status]);

  useEffect(() => {
    const q = handle.trim();
    if (view.status !== "OPEN" || !view.isOrganizer || q.length < 2) {
      setSuggestions([]);
      return;
    }
    const timer = window.setTimeout(() => {
      void api<{ people: Person[] }>(`/api/users/search?q=${encodeURIComponent(q)}`)
        .then((r) => setSuggestions(r.people.filter((p) => !members.some((m) => m.handle === p.handle))))
        .catch(() => setSuggestions([]));
    }, 250);
    return () => window.clearTimeout(timer);
  }, [handle, view.status, view.isOrganizer, members]);

  async function copy(text: string, message: string) {
    try {
      await navigator.clipboard.writeText(text);
      toast.add({ title: message });
    } catch {
      toast.add({ title: "Copy did not work. Select the text and copy it." });
    }
  }

  async function shareInvite() {
    const text = inviteMessage(view.title, link, view.code, t.event, v.emoji, t.tab);
    if (typeof navigator.share === "function") {
      try {
        await navigator.share({ title: `${t.event}: ${view.title}`, text, url: link });
        return;
      } catch {
        return; // cancelled
      }
    }
    await copy(text, "Invite copied. Paste it in your group chat.");
  }

  function markOpened() {
    localStorage.setItem(`santa_opened_${view.code}`, "1");
    setOpened(true);
  }

  function ask(title: string, body: string, action: string, run: () => Promise<unknown>) {
    setConfirm({ title, body, action, run });
  }

  const days = view.daysLeft;
  const countdown = countdownText(days);
  const giftee = view.giftee;
  const santa = view.santa;

  return (
    <main className="mx-auto max-w-3xl space-y-8 px-5 pb-24">
      {confetti && <Confetti />}
      <div>
        <p className="kicker">{t.event}</p>
        <h1 className="mt-2 text-5xl">{view.title}</h1>
        <div className="mt-4 flex flex-wrap items-center gap-2">
          <Pill>{santaStatusLabel(view.status)}</Pill>
          {countdown && view.status !== "REVEALED" && <Pill tone="sage">{countdown}</Pill>}
          {view.budgetPaise ? <Pill tone="quiet">Budget {formatInr(view.budgetPaise)}</Pill> : null}
          {view.exchangeAt && <Pill tone="quiet">Exchange {shortDate(view.exchangeAt)}</Pill>}
          {view.myTeam && <Pill>{view.myTeam}</Pill>}
        </div>
        {v.mechanics.countdown && view.status !== "REVEALED" && <div className="mt-4"><NewYearCountdown /></div>}
        {view.note.trim() && <p className="mt-4 max-w-xl text-sm leading-6 text-muted-foreground">{view.note}</p>}
      </div>

      {view.myStatus === "JOINED" && view.status !== "REVEALED" && (
        <>
          <ProgressRow steps={view.progress.steps} done={view.progress.done} glyph={glyph} community={view.community} />
          {v.mechanics.intent && (
            <IntentBox key={view.myIntent} code={view.code} label={t.intentLabel} hint={t.intentHint} placeholder={t.intentPlaceholder} initial={view.myIntent} />
          )}
        </>
      )}

      {v.mechanics.teams && view.status !== "OPEN" && (
        <section className="space-y-3" data-testid="teams">
          <h2 className="text-3xl">Teams</h2>
          <div className="grid gap-3 sm:grid-cols-2">
            {v.teams
              .map((name) => ({ name, people: members.filter((m) => m.team === name) }))
              .filter((team) => team.people.length > 0)
              .map((team) => (
                <div key={team.name} className="rounded-2xl border border-border bg-card p-4">
                  <p className="text-sm font-semibold">{team.name}</p>
                  <p className="mt-1 text-xs text-muted-foreground">{team.people.map((m) => (m.isMe ? "You" : m.displayName.split(" ")[0])).join(", ")}</p>
                </div>
              ))}
          </div>
        </section>
      )}

      {view.myStatus === "INVITED" && (
        <section className="rounded-2xl border border-border bg-card p-5">
          <p className="display text-2xl">{view.organizer.displayName} invited you.</p>
          <div className="mt-4 flex flex-wrap gap-3">
            <Button disabled={busy} className="h-10 px-5" onClick={() => act("join", {}, "You are in!")}>Join</Button>
            <Button
              disabled={busy}
              variant="outline"
              className="h-10 px-5"
              onClick={async () => {
                if (await act("leave")) router.push("/santa");
              }}
            >
              Decline
            </Button>
          </div>
        </section>
      )}

      {view.myStatus !== "INVITED" && view.status === "OPEN" && (
        <>
          <Flourish className="santa-hero" particles={v.particles} captions={t.tapCaptions}>
            <p className="kicker kicker-gold">Join code</p>
            <p className="santa-code mt-3" data-testid="santa-code">{view.code}</p>
            <p className="muted mt-3 text-sm">Share it with everyone who should be in the draw.</p>
            <div className="mt-5 flex flex-wrap gap-3">
              <Button type="button" className="santa-gold-button h-10 px-4" onClick={shareInvite} disabled={!link}>
                Share invite
              </Button>
              <Button type="button" variant="outline" className="h-10 border-white/40 bg-transparent px-4 text-inherit hover:bg-white/10" onClick={() => copy(link, "Link copied.")} disabled={!link}>
                Copy link
              </Button>
              <Button type="button" variant="outline" className="h-10 border-white/40 bg-transparent px-4 text-inherit hover:bg-white/10" onClick={() => copy(view.code, "Code copied.")}>
                Copy code
              </Button>
            </div>
          </Flourish>

          <section className="space-y-3">
            <h2 className="text-3xl">Who is in · {joined.length}</h2>
            <ul className="rounded-2xl border border-border bg-card px-5">
              {members.map((m, i) => (
                <li key={m.handle} className={`flex items-center gap-3 py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                  <Portrait small name={m.displayName} src={avatar(m)} />
                  <div className="min-w-0 flex-1">
                    <p className="text-sm font-medium">{m.isMe ? `${m.displayName} (you)` : m.displayName}</p>
                    {(m.isOrganizer || m.status === "INVITED") && (
                      <p className="text-xs text-muted-foreground">{m.status === "INVITED" ? "Invited, not joined yet" : "Organizer"}</p>
                    )}
                  </div>
                  {view.isOrganizer && !m.isOrganizer && (
                    <button
                      type="button"
                      className="text-xs text-muted-foreground underline-offset-4 hover:text-destructive hover:underline"
                      onClick={() => ask(`Remove ${m.displayName}?`, "They will be taken out of the event.", "Remove", () => act("members", { handle: m.handle }, `${m.displayName} was removed.`))}
                    >
                      Remove
                    </button>
                  )}
                </li>
              ))}
            </ul>
          </section>

          {view.isOrganizer ? (
            <>
              <section className="space-y-2">
                <h2 className="text-2xl">Invite by page name</h2>
                <p className="text-sm text-muted-foreground">For people who chose to be found. Anyone else can join with the code or the link.</p>
                <form
                  className="flex gap-2"
                  onSubmit={async (event) => {
                    event.preventDefault();
                    if (handle.trim().length < 2) return;
                    if (await act("invite", { handle: handle.trim() }, "Invite sent.")) setHandle("");
                  }}
                >
                  <Input value={handle} onChange={(e) => setHandle(e.target.value)} placeholder="Page name, like asha" aria-label="Page name" className="h-10 flex-1" autoComplete="off" />
                  <Button type="submit" variant="outline" disabled={busy} className="h-10 px-4">Invite</Button>
                </form>
                {suggestions.length > 0 && (
                  <ul className="rounded-xl border border-border bg-card">
                    {suggestions.map((p) => (
                      <li key={p.handle}>
                        <button type="button" className="flex w-full items-center gap-3 px-3 py-2 text-left text-sm hover:bg-muted" onClick={() => setHandle(p.handle)}>
                          <Portrait small name={p.displayName} src={avatar(p)} />
                          {p.displayName} <span className="text-muted-foreground">/u/{p.handle}</span>
                        </button>
                      </li>
                    ))}
                  </ul>
                )}
              </section>
              <section className="space-y-3">
                <Button
                  type="button"
                  className="h-12 w-full text-base"
                  disabled={busy || !view.canDraw}
                  onClick={() => ask("Draw the names?", "Everyone gets one person to gift. This locks the event and cannot be redone.", "Draw names", () => act("draw", {}, "Names drawn. Time for secrets!"))}
                >
                  Draw names
                </Button>
                {!view.canDraw && (
                  <p className="text-center text-sm text-muted-foreground">
                    {need > 0 ? `You need ${need} more ${need === 1 ? "person" : "people"} to join before you can draw.` : "Waiting for people to join."}
                  </p>
                )}
                <div className="text-center">
                  <button
                    type="button"
                    className="text-sm text-destructive underline-offset-4 hover:underline"
                    onClick={() => ask("Cancel this event?", "Everything is deleted, including the draw. This cannot be undone.", "Cancel event", async () => {
                      if (await act("cancel")) router.push("/santa");
                    })}
                  >
                    Cancel this event
                  </button>
                </div>
              </section>
            </>
          ) : (
            <section className="space-y-4">
              <Link href="/me" className="block rounded-2xl bg-[var(--tint-sage)] p-4 text-sm leading-6 text-[var(--on-sage)]">
                Add a few wishes to your shelf. Once names are drawn, only your {t.giver} will see them. →
              </Link>
              <Button
                type="button"
                variant="outline"
                className="h-10 px-4"
                disabled={busy}
                onClick={() => ask("Leave this event?", "You can rejoin with the code until the names are drawn.", "Leave", async () => {
                  if (await act("leave")) router.push("/santa");
                })}
              >
                Leave event
              </Button>
            </section>
          )}
        </>
      )}

      {view.myStatus !== "INVITED" && view.status === "DRAWN" && (
        <>
          {giftee ? (
            !opened ? (
              <section className="rounded-3xl border border-border bg-card px-5 py-8">
                <GiftBox onOpened={markOpened} title={t.giftBoxTitle} />
              </section>
            ) : (
              <section className="space-y-5">
                <div className="flex items-center gap-5 rounded-3xl bg-[color-mix(in_oklch,var(--primary)_12%,var(--card))] p-5" data-testid="giftee-card">
                  <Portrait name={giftee.displayName} src={avatar(giftee)} />
                  <div>
                    <p className="kicker kicker-primary">Your {t.recipient}</p>
                    <h2 className="text-4xl">{giftee.displayName}</h2>
                    {giftee.city && <p className="text-sm text-muted-foreground">{giftee.city}</p>}
                  </div>
                </div>
                <p className="text-sm leading-6 text-muted-foreground">
                  {view.budgetPaise ? `Keep it near ${formatInr(view.budgetPaise)}. ` : ""}Shh, they must not find out it is you.
                </p>
                {giftee.intent && (
                  <div className="rounded-2xl bg-[var(--tint-sage)] p-4 text-[var(--on-sage)]" data-testid="giftee-intent">
                    <p className="kicker" style={{ color: "inherit" }}>What {giftee.displayName.split(" ")[0]} told you</p>
                    <p className="mt-1 text-sm leading-6">{giftee.intent}</p>
                  </div>
                )}
                <div>
                  <h3 className="text-3xl">{giftee.displayName}’s wishlist</h3>
                  <p className="text-xs text-muted-foreground">Only you can see this.</p>
                </div>
                <div className="space-y-4 rounded-2xl border border-border bg-card p-5">
                  <Facts g={giftee} />
                  {giftee.shelf.length === 0 && !giftee.likes && !giftee.giftNote && (
                    <p className="text-sm text-muted-foreground">{giftee.displayName} has not added anything yet. A {t.clue} might nudge them to.</p>
                  )}
                  {giftee.shelf.map((w) => (
                    <div key={w.id} className="flex items-center gap-4 border-t border-border pt-4 first:border-0 first:pt-0">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      {w.imageType || w.imageUrl ? <img src={w.imageType ? `/api/items/${w.id}/image` : w.imageUrl} alt="" className="gift-thumb" /> : <div className="gift-thumb grid place-items-center text-xl">🎁</div>}
                      <div className="min-w-0 flex-1">
                        <p className="text-sm font-medium">{w.title}</p>
                        <p className="text-xs text-muted-foreground">{[w.amountPaise > 0 ? formatInr(w.amountPaise) : "", w.merchant].filter(Boolean).join(" · ")}</p>
                      </div>
                      {w.url && (
                        <a href={w.url} target="_blank" rel="noreferrer noopener" className="text-sm text-primary underline-offset-4 hover:underline">
                          Shop
                        </a>
                      )}
                    </div>
                  ))}
                </div>

                <div className="space-y-3">
                  <div>
                    <h3 className="text-3xl">Send a {t.clue}</h3>
                    <p className="text-xs text-muted-foreground">Anonymous, signed with your codename. {giftee.cluesLeft} left.</p>
                  </div>
                  {giftee.cluesSent.map((c) => (
                    <p key={c.id} className="rounded-xl bg-muted px-4 py-3 text-sm">✓ {c.text}</p>
                  ))}
                  {giftee.cluesLeft > 0 && (
                    <>
                      <div className="flex flex-wrap gap-2">
                        {t.prompts.map((prompt) => (
                          <button key={prompt} type="button" className="rounded-full border border-border bg-card px-3 py-1.5 text-xs hover:bg-muted" onClick={() => setClue(prompt)}>
                            {prompt}
                          </button>
                        ))}
                      </div>
                      <Textarea value={clue} onChange={(e) => setClue(e.target.value)} maxLength={140} rows={2} placeholder="Something fun that does not give you away" aria-label="Your clue" />
                      <Button
                        type="button"
                        className="h-10 px-5"
                        disabled={busy || clue.trim().length < 2}
                        onClick={async () => {
                          if (await act("clues", { text: clue.trim() }, "Sent. Sneaky!")) setClue("");
                        }}
                      >
                        Send {t.clue}
                      </Button>
                    </>
                  )}
                </div>
              </section>
            )
          ) : (
            <p className="rounded-2xl border border-border bg-card p-5 text-sm text-muted-foreground">You are not part of this draw.</p>
          )}

          {santa && (
            <>
              <section className="space-y-3">
                <div>
                  <h2 className="text-3xl">{cap(t.clues)} from your {t.giver}</h2>
                  <p className="text-xs text-muted-foreground">Signed {santa.codename}.</p>
                </div>
                {santa.clues.length === 0 ? (
                  <p className="rounded-xl bg-muted px-4 py-3 text-sm text-muted-foreground">Nothing yet. Your {t.giver} is thinking…</p>
                ) : (
                  santa.clues.map((c) => (
                    <div key={c.id} className="clue max-w-md">
                      <p className="text-sm leading-6">{c.text}</p>
                      <p className="mt-1 text-xs font-semibold text-primary">— {santa.codename}</p>
                    </div>
                  ))
                )}
              </section>
              <section className="space-y-3">
                <div>
                  <h2 className="text-3xl">Guess your {t.giver}</h2>
                  <p className="text-xs text-muted-foreground">You get one guess. The answer is revealed on {t.reveal}.</p>
                </div>
                {santa.guess ? (
                  <p className="rounded-xl bg-[var(--tint-sage)] px-4 py-3 text-sm text-[var(--on-sage)]">You guessed {santa.guess.displayName}. We will see on Reveal Day!</p>
                ) : santa.canGuess ? (
                  <div className="flex flex-wrap gap-2">
                    <select value={guess} onChange={(e) => setGuess(e.target.value)} aria-label="I think it is" className="h-10 min-w-[12rem] flex-1 rounded-lg border border-input bg-card px-3 text-sm">
                      <option value="">I think it is…</option>
                      {joined.filter((m) => !m.isMe).map((m) => (
                        <option key={m.handle} value={m.handle}>{m.displayName}</option>
                      ))}
                    </select>
                    <Button
                      type="button"
                      className="h-10 px-5"
                      disabled={busy || !guess}
                      onClick={() => ask("Lock in your guess?", "You only get one.", "Lock it in", () => act("guess", { handle: guess }, "Guess locked in."))}
                    >
                      Lock in my guess
                    </Button>
                  </div>
                ) : null}
              </section>
            </>
          )}

          {view.isOrganizer && (
            <section className="santa-hero space-y-3">
              <h2 className="text-3xl">{t.reveal}</h2>
              <p className="muted text-sm leading-6">
                {view.exchangeAt ? `Everyone is revealed automatically on ${shortDate(view.exchangeAt)}, or you can do it now.` : "When everyone has exchanged gifts, reveal who gave to whom."}
              </p>
              <Button
                type="button"
                className="santa-gold-button h-10 px-5"
                disabled={busy}
                onClick={() => ask("Reveal everyone?", `Every ${t.giver} is shown to the whole group. This cannot be undone.`, "Reveal", () => act("reveal"))}
              >
                Reveal everyone
              </Button>
            </section>
          )}
          {view.isOrganizer && (
            <div className="text-center">
              <button
                type="button"
                className="text-sm text-destructive underline-offset-4 hover:underline"
                onClick={() => ask("Cancel this event?", "Everything is deleted, including the draw. This cannot be undone.", "Cancel event", async () => {
                  if (await act("cancel")) router.push("/santa");
                })}
              >
                Cancel this event
              </button>
            </div>
          )}
        </>
      )}

      {view.myStatus !== "INVITED" && view.status === "REVEALED" && (
        <>
          {santa?.revealed && (
            <section className="santa-hero text-center" data-testid="santa-revealed">
              <div className="mx-auto w-fit"><Portrait name={santa.revealed.displayName} src={avatar(santa.revealed)} /></div>
              <p className="kicker kicker-gold mt-5">Your {t.giver} was</p>
              <p className="display mt-1 text-5xl">{santa.revealed.displayName}</p>
              <p className="mt-4">
                <span className="santa-pill santa-gold-button">
                  {santa.guess ? (santa.revealed.correct ? "You guessed it!" : "Not who you guessed") : "You did not guess"}
                </span>
              </p>
            </section>
          )}
          {giftee && (
            <p className="flex items-center gap-3 rounded-2xl bg-[color-mix(in_oklch,var(--primary)_12%,var(--card))] p-4 text-sm leading-6">
              <FestivalMark festival={v} size={32} />
              {giftee.guessedMe ? `You were ${giftee.displayName}’s ${t.giver}, and they guessed you!` : `You were ${giftee.displayName}’s ${t.giver}.`}
            </p>
          )}
          {view.chain && (
            <section className="space-y-3">
              <h2 className="text-3xl">Who gave to whom</h2>
              <ul className="rounded-2xl border border-border bg-card px-5">
                {view.chain.pairs.map((p, i) => (
                  <li key={`${p.santa.handle}-${p.giftee.handle}`} className={`py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                    <p className="text-sm font-medium">{p.santa.displayName} → {p.giftee.displayName}</p>
                    {p.codename && <p className="text-xs text-muted-foreground">was {p.codename}</p>}
                  </li>
                ))}
              </ul>
              {view.chain.scoreboard.length > 0 && (
                <div className="space-y-2" data-testid="scoreboard">
                  <h3 className="text-2xl">{glyph} Top of the table</h3>
                  <ol className="rounded-2xl border border-border bg-card px-5">
                    {view.chain.scoreboard.map((row, i) => (
                      <li key={row.handle} className={`flex items-center gap-3 py-3 ${i > 0 ? "border-t border-border" : ""}`}>
                        <span className="w-5 text-sm font-semibold text-muted-foreground">{i + 1}</span>
                        <span className="flex-1 text-sm font-medium">{row.displayName}{row.team ? <span className="santa-pill quiet ml-2">{row.team}</span> : null}</span>
                        <span className="text-sm font-semibold">{row.points} pts</span>
                      </li>
                    ))}
                  </ol>
                  <p className="text-xs text-muted-foreground">1 point for joining, 1 for each {t.clue} sent, and 3 for finding your {t.giver}.</p>
                </div>
              )}
              {view.chain.teams.length > 0 && (
                <div className="grid gap-3 sm:grid-cols-2" data-testid="team-totals">
                  {view.chain.teams.map((team, i) => (
                    <div key={team.name} className={`rounded-2xl border p-4 ${i === 0 ? "border-primary bg-[color-mix(in_oklch,var(--primary)_10%,var(--card))]" : "border-border bg-card"}`}>
                      <p className="text-sm font-semibold">{i === 0 ? "🏆 " : ""}{team.name}</p>
                      <p className="mt-1 text-xs text-muted-foreground">{team.points} points from {team.members} {team.members === 1 ? "person" : "people"}</p>
                    </div>
                  ))}
                </div>
              )}
              <p className="rounded-xl bg-[var(--tint-sage)] px-4 py-3 text-sm leading-6 text-[var(--on-sage)]">
                {view.chain.correctGuessers.length === 0
                  ? `${view.chain.guessesMade} guessed. No one found their ${t.giver}. Well hidden!`
                  : `Sharp guessers: ${view.chain.correctGuessers.map((c) => c.displayName).join(", ")}.`}
              </p>
            </section>
          )}
        </>
      )}

      <div className="flex flex-wrap items-center gap-3 border-t border-border pt-6">
        <OpenInApp path={`/s/${view.code}`} />
        <Link href="/santa" className="text-sm text-muted-foreground underline-offset-4 hover:text-foreground hover:underline">All gift exchanges</Link>
      </div>

      {confirm && (
        <div className="fixed inset-0 z-50 grid place-items-center bg-black/50 p-5" role="dialog" aria-modal="true" aria-label={confirm.title}>
          <div className="w-full max-w-sm space-y-4 rounded-3xl border border-border bg-popover p-6 shadow-xl">
            <h2 className="text-2xl">{confirm.title}</h2>
            <p className="text-sm leading-6 text-muted-foreground">{confirm.body}</p>
            <div className="flex justify-end gap-3">
              <Button type="button" variant="outline" className="h-10 px-4" onClick={() => setConfirm(null)}>Not now</Button>
              <Button
                type="button"
                className="h-10 px-4"
                disabled={busy}
                onClick={async () => {
                  const run = confirm.run;
                  setConfirm(null);
                  await run();
                }}
              >
                {confirm.action}
              </Button>
            </div>
          </div>
        </div>
      )}
    </main>
  );
}
