"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { PotRing } from "@/components/pot-ring";
import { Portrait } from "@/components/portrait";
import { api } from "@/lib/client";
import { ProductPicture, uploadItemPhoto, useLocalPhoto } from "@/components/product-picture";
import { BANDS, formatInr, occasionLabel } from "@/lib/money";
import { shopPreviewHint } from "@/lib/shop-copy";

type Person = { displayName: string; handle: string };
type Item = {
  id: string;
  title: string;
  url: string | null;
  imageUrl: string | null;
  merchant: string;
  note: string;
  amountPaise: number;
  priceBand: string;
  kind: string;
  priority: string;
  status: string;
  youSelected: boolean;
  claimer: Person | null;
  fundedPaise: number;
  withinPot: boolean;
};
type View = {
  role: string;
  isOrganizer: boolean;
  isHonoree: boolean;
  canClaimHonoree: boolean;
  claimLinkOpen: boolean;
  invitePending: boolean;
  selfList: boolean;
  receiverClaimToken: string | null;
  privacy: {
    tone: "named" | "anonymous";
    title: string;
    body: string;
    organizerLine: string;
    gifterLine: string;
  };
  occasion: {
    code: string;
    title: string;
    occasionType: string;
    setting: string;
    note: string;
    eventAt: string | null;
    honoreeName: string;
    honoree: Person | null;
    linkedProfile: { handle: string; displayName: string; city: string; hasAvatar: boolean; likes: string } | null;
    organizer: Person;
    status: string;
    potPrivacy: "NAMED" | "ANONYMOUS";
    suggestedPaise: number[];
    targetPaise: number | null;
    settlementNote: string;
  };
  pot: { totalPaise: number; chipInCount: number };
  items: Item[];
  breakdown: { id: string; amountPaise: number; note: string; itemTitle: string | null; contributor: Person }[] | null;
  myContributions: { id: string; amountPaise: number; note: string; itemTitle: string | null }[];
  signedIn: boolean;
};

export function OccasionBoard({ view }: { view: View }) {
  const router = useRouter();
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [chipOpen, setChipOpen] = useState(false);
  const [wishOpen, setWishOpen] = useState(false);
  const [amount, setAmount] = useState(String((view.occasion.suggestedPaise[1] ?? view.occasion.suggestedPaise[0] ?? 50000) / 100));
  const [note, setNote] = useState("");
  const [goalId, setGoalId] = useState<string>("");
  const [wish, setWish] = useState({ title: "", amount: "", note: "", kind: "EXCLUSIVE", url: "", imageUrl: "", merchant: "" });
  const [wishError, setWishError] = useState("");
  const photo = useLocalPhoto();
  const [pulling, setPulling] = useState(false);
  const [pullNote, setPullNote] = useState("");
  const [settleNote, setSettleNote] = useState("");
  const [freshInvite, setFreshInvite] = useState("");

  useEffect(() => {
    if (!view.isHonoree) return;
    const url = new URL(window.location.href);
    if (!url.searchParams.has("claim")) return;
    url.searchParams.delete("claim");
    window.history.replaceState(null, "", `${url.pathname}${url.search}`);
  }, [view.isHonoree]);

  const goals = view.items.filter((item) => item.kind === "GOAL");
  const gifts = view.items.filter((item) => item.kind !== "GOAL");
  const anonymous = view.occasion.potPrivacy === "ANONYMOUS";
  const showAside = Boolean(view.breakdown) || (view.isHonoree && anonymous) || view.isOrganizer || view.myContributions.length > 0;

  async function run(task: () => Promise<void>) {
    setBusy(true);
    setError("");
    try {
      await task();
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "That did not go through.");
    } finally {
      setBusy(false);
    }
  }

  async function pay() {
    const rupees = Number(amount);
    if (!Number.isInteger(rupees) || rupees < 10) {
      setError("Enter whole rupees, at least ₹10.");
      return;
    }
    await run(async () => {
      const started = await api<{
        mode: "razorpay";
        contributionId: string;
        amountPaise: number;
        keyId?: string;
        orderId?: string;
      }>("/api/contributions", {
        method: "POST",
        body: JSON.stringify({
          code: view.occasion.code,
          amountRupees: rupees,
          note,
          itemId: goalId || null,
        }),
      });
      await openRazorpay(started);
      setChipOpen(false);
    });
  }

  return (
    <div className={`page-enter mx-auto grid w-full max-w-5xl gap-10 px-5 pb-20 ${showAside ? "lg:grid-cols-[minmax(0,1.4fr)_minmax(260px,0.7fr)]" : ""}`}>
      <div>
        <p className="kicker">
          {occasionLabel(view.occasion.occasionType)}
          {view.occasion.eventAt ? ` · ${formatDay(view.occasion.eventAt)}` : ""}
        </p>
        <h1 className="mt-2 text-5xl leading-[0.95] md:text-6xl">{view.occasion.title}</h1>
        <p className="mt-3 text-lg text-muted-foreground">For {view.occasion.honoreeName}</p>
        {view.occasion.linkedProfile && (
          <Link href={`/u/${view.occasion.linkedProfile.handle}`} className="mt-4 flex max-w-xl items-center gap-3 rounded-2xl border p-3">
            <Portrait
              small
              name={view.occasion.linkedProfile.displayName}
              src={view.occasion.linkedProfile.hasAvatar ? `/api/users/${view.occasion.linkedProfile.handle}/avatar` : ""}
            />
            <span>
              <span className="block text-sm font-medium">{view.occasion.linkedProfile.displayName}&apos;s page</span>
              <span className="block text-sm text-muted-foreground">
                {view.occasion.linkedProfile.likes
                  ? `Likes ${view.occasion.linkedProfile.likes.slice(0, 140)}`
                  : view.occasion.linkedProfile.city || "What they like, and what they would love to be given"}
              </span>
            </span>
          </Link>
        )}
        {view.occasion.note && <p className="mt-4 max-w-xl text-sm leading-6">{view.occasion.note}</p>}
        <RoleNote view={view} />

        <div className={`banner mt-6 ${anonymous ? "banner-anonymous" : "banner-named"}`}>
          <p className="kicker" style={{ color: "inherit", opacity: 0.75 }}>{view.privacy.title}</p>
          <p className="mt-1 text-sm leading-6">{view.privacy.body}</p>
          {view.isOrganizer && !view.isHonoree && <p className="mt-2 text-sm leading-6">{view.privacy.organizerLine}</p>}
          {view.isHonoree && view.privacy.tone === "named" && (
            <p className="mt-2 text-sm leading-6">You can see who paid and how much. Nobody else on this page can.</p>
          )}
          {!view.isHonoree && !view.isOrganizer && view.signedIn && <p className="mt-2 text-sm leading-6">{view.privacy.gifterLine}</p>}
        </div>

        <div className="mt-8">
          <PotRing totalPaise={view.pot.totalPaise} targetPaise={view.occasion.targetPaise} count={view.pot.chipInCount} />
        </div>

        <div className="mt-6 flex flex-wrap gap-2">
          {!view.isHonoree && (
            <Button className="h-10 px-4" onClick={() => (view.signedIn ? setChipOpen(true) : (window.location.href = `/login?next=/o/${view.occasion.code}`))}>
              Chip in
            </Button>
          )}
          {(view.isHonoree || view.isOrganizer) && view.occasion.status === "OPEN" && (
            <Button variant="outline" className="h-10 px-4" onClick={() => setWishOpen(true)}>
              {view.selfList || view.isHonoree ? "Add something I want" : "Add a product"}
            </Button>
          )}
          {view.canClaimHonoree && (
            <Button
              className="h-10 px-4"
              disabled={busy}
              onClick={() =>
                run(async () => {
                  await api(`/api/occasions/${view.occasion.code}/claim-honoree`, {
                    method: "POST",
                    body: JSON.stringify({ token: view.receiverClaimToken ?? undefined }),
                  });
                  router.replace(`/o/${view.occasion.code}`);
                })
              }
            >
              This list is mine
            </Button>
          )}
          {!view.signedIn && view.claimLinkOpen && (
            <Button className="h-10 px-4" onClick={() => { window.location.href = `/login?next=${encodeURIComponent(window.location.pathname + window.location.search)}`; }}>
              Sign in to keep this list
            </Button>
          )}
        </div>
        {error && <p className="mt-3 text-sm text-destructive">{error}</p>}
        {view.occasion.status === "SETTLED" && (
          <p className="mt-4 text-sm">This list is closed. {view.occasion.settlementNote}</p>
        )}

        <div className="mt-10">
          {BANDS.map((band) => {
            const rows = gifts.filter((item) => item.priceBand === band.id);
            if (rows.length === 0) return null;
            return (
              <section key={band.id} className="mt-6">
                <h2 className="text-2xl">{band.label}</h2>
                <ul>{rows.map((item) => <GiftRow key={item.id} item={item} view={view} busy={busy} run={run} />)}</ul>
              </section>
            );
          })}
          {goals.length > 0 && (
            <section className="mt-8">
              <h2 className="text-2xl">Give together</h2>
              <ul>
                {goals.map((item) => (
                  <li key={item.id} className="gift">
                    <div>
                      <p className="gift-title font-medium">{item.title}</p>
                      <p className="text-sm text-muted-foreground">
                        {formatInr(item.fundedPaise)} of {formatInr(item.amountPaise)} earmarked
                        {item.note ? ` · ${item.note}` : ""}
                      </p>
                    </div>
                    {!view.isHonoree && view.occasion.status === "OPEN" && (
                      <Button variant="outline" className="h-8" onClick={() => { setGoalId(item.id); setChipOpen(true); }}>
                        Add to this
                      </Button>
                    )}
                  </li>
                ))}
              </ul>
            </section>
          )}
          {view.items.length === 0 && (
            <p className="mt-8 text-sm text-muted-foreground">
              {view.selfList || view.isHonoree
                ? "Nothing here yet. Paste a shop link for something you would like."
                : view.isOrganizer
                  ? "Nothing here yet. You can add a few products, or wait for them to add their own after they join."
                  : "No products yet. The person this is for adds what they would like."}
            </p>
          )}
        </div>
      </div>

      {showAside && (
      <aside className="space-y-8 lg:pt-8">
        {view.breakdown && (
          <section>
            <p className="kicker">Only you can see this</p>
            <h2 className="mt-1 text-3xl">Who gave</h2>
            {view.breakdown.length === 0 ? (
              <p className="mt-3 text-sm text-muted-foreground">Nothing in the pot yet.</p>
            ) : (
              <ul className="mt-2">
                {view.breakdown.map((row) => (
                  <li key={row.id} className="border-b border-border py-3 text-sm">
                    <p className="font-medium">{row.contributor.displayName}</p>
                    <p>{formatInr(row.amountPaise)}{row.itemTitle ? ` · ${row.itemTitle}` : ""}</p>
                    {row.note && <p className="text-muted-foreground">{row.note}</p>}
                  </li>
                ))}
              </ul>
            )}
          </section>
        )}
        {view.isHonoree && anonymous && (
          <section className="banner banner-anonymous">
            <p className="kicker" style={{ color: "inherit", opacity: 0.75 }}>Hidden from you too</p>
            <p className="mt-1 text-sm leading-6">This pot was set to anonymous. You can see the total, not who paid or how much each person gave.</p>
          </section>
        )}
        {view.isOrganizer && !view.isHonoree && (
          <section>
            <p className="kicker">Who is bringing what</p>
            <h2 className="mt-1 text-3xl">Gifts claimed</h2>
            <p className="mt-2 text-sm leading-6 text-muted-foreground">
              You can see who claimed each product, so two people do not buy the same thing. {view.occasion.honoreeName} sees that it is taken, not who is bringing it.
            </p>
          </section>
        )}
        {view.isOrganizer && view.invitePending && (
          <section>
            <p className="kicker">Private link</p>
            <h2 className="mt-1 text-3xl">{view.occasion.honoreeName} has not joined</h2>
            <p className="mt-2 text-sm leading-6 text-muted-foreground">
              The first private link is shown only when you create the list, because Uphaar stores it as a hash and cannot show it again. Make a new one if they have not joined yet. After they join, they just sign in.
            </p>
            {freshInvite ? (
              <p className="mt-3 break-all text-sm">{freshInvite}</p>
            ) : (
              <Button
                variant="outline"
                className="mt-3 h-10"
                disabled={busy}
                onClick={() =>
                  run(async () => {
                    const result = await api<{ receiverClaimToken: string }>(`/api/occasions/${view.occasion.code}/invite`, { method: "POST" });
                    setFreshInvite(`${window.location.origin}/o/${view.occasion.code}?claim=${result.receiverClaimToken}`);
                  })
                }
              >
                Make a new private link
              </Button>
            )}
          </section>
        )}
        {view.isOrganizer && (
          <section>
            <p className="kicker">When the occasion is over</p>
            <h2 className="mt-1 text-3xl">Close the list</h2>
            <p className="mt-2 text-sm leading-6 text-muted-foreground">
              Closing stops new gifts and new payments. The products stay on the page.
              {anonymous ? " The pot is anonymous, so you still only see the total." : " You still only see the pot total. The receiver sees who paid, if you chose that."}
            </p>
            {view.occasion.status === "OPEN" && (
              <div className="mt-3 space-y-2">
                <Textarea value={settleNote} onChange={(event) => setSettleNote(event.target.value)} placeholder="Optional note, such as where the money went" />
                <Button
                  variant="outline"
                  className="h-10"
                  disabled={busy}
                  onClick={() => run(() => api(`/api/occasions/${view.occasion.code}/settle`, { method: "POST", body: JSON.stringify({ note: settleNote }) }))}
                >
                  Close the list
                </Button>
              </div>
            )}
          </section>
        )}
        {view.myContributions.length > 0 && (
          <section>
            <p className="kicker">Your chip-ins</p>
            <ul className="mt-2">
              {view.myContributions.map((row) => (
                <li key={row.id} className="border-b border-border py-2 text-sm">
                  {formatInr(row.amountPaise)}{row.itemTitle ? ` · ${row.itemTitle}` : ""}
                  {row.note ? ` · ${row.note}` : ""}
                </li>
              ))}
            </ul>
            <p className="mt-2 text-xs text-muted-foreground">
              {anonymous ? "These lines stay on your screen. The receiver and organizer do not see them." : "Other gifters cannot see this. The receiver can."}
            </p>
          </section>
        )}
      </aside>
      )}

      <Dialog open={chipOpen} onOpenChange={setChipOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Chip in</DialogTitle>
            <DialogDescription>{anonymous ? view.privacy.body : view.privacy.gifterLine}</DialogDescription>
          </DialogHeader>
          <div className={`banner ${anonymous ? "banner-anonymous" : "banner-named"}`}>
            <p className="text-sm leading-6">{anonymous ? "Anonymous pot. Pay whatever you like. Nobody sees that it was you." : "The receiver will see your name and this amount. Other gifters will not."}</p>
          </div>
          <div className="flex flex-wrap gap-2">
            {view.occasion.suggestedPaise.map((paise) => (
              <Button key={paise} type="button" variant="outline" className="h-8" onClick={() => setAmount(String(paise / 100))}>
                {formatInr(paise)}
              </Button>
            ))}
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="amount">Amount in rupees</Label>
            <Input id="amount" inputMode="decimal" value={amount} onChange={(event) => setAmount(event.target.value)} className="h-10" />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="note">Note, optional</Label>
            <Input id="note" value={note} onChange={(event) => setNote(event.target.value)} className="h-10" />
          </div>
          {goals.length > 0 && (
            <div className="space-y-1.5">
              <Label htmlFor="goal">Put it toward</Label>
              <select id="goal" className="h-10 w-full rounded-lg border bg-transparent px-2 text-sm" value={goalId} onChange={(event) => setGoalId(event.target.value)}>
                <option value="">The shared pot</option>
                {goals.map((goal) => (
                  <option key={goal.id} value={goal.id}>{goal.title}</option>
                ))}
              </select>
            </div>
          )}
          <Button className="h-10" disabled={busy} onClick={pay}>Pay {amount ? `₹${amount}` : ""}</Button>
          <p className="text-xs text-muted-foreground">A chip-in stays pending until Razorpay confirms it. Nothing is marked paid without that.</p>
        </DialogContent>
      </Dialog>

      <Dialog open={wishOpen} onOpenChange={setWishOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Add a product</DialogTitle>
            <DialogDescription>Paste a shop link. When the shop sends a preview, the name, photo, and price fill in. If it doesn’t send a photo, add one. You can correct any of it. A claim reserves the gift. You buy it on the shop.</DialogDescription>
          </DialogHeader>
          <div className="space-y-1.5">
            <Label htmlFor="link">Product link</Label>
            <div className="flex gap-2">
              <Input id="link" value={wish.url} onChange={(event) => setWish({ ...wish, url: event.target.value })} placeholder="Blinkit, Flipkart, Amazon, Zepto…" className="h-10" />
              <Button
                type="button"
                variant="outline"
                className="h-10"
                disabled={pulling || !wish.url}
                onClick={() => {
                  setPulling(true);
                  setPullNote("");
                  void api<{ title: string; imageUrl: string; amountRupees: number | null; currency: string | null; merchant: string; url: string; detail?: string }>("/api/unfurl", {
                    method: "POST",
                    body: JSON.stringify({ url: wish.url }),
                  })
                    .then((product) => {
                      setWish((current) => ({
                        ...current,
                        title: product.title || current.title,
                        amount: product.amountRupees ? String(product.amountRupees) : current.amount,
                        url: product.url,
                        imageUrl: product.imageUrl,
                        merchant: product.merchant,
                      }));
                      if (product.detail) {
                        setPullNote(product.detail);
                      } else if (!product.amountRupees) {
                        setPullNote(
                          product.currency && product.currency !== "INR"
                            ? `The shop lists this in ${product.currency}. Enter the price in rupees.`
                            : "Uphaar could not read a price. Add it in rupees.",
                        );
                      }
                    })
                    .catch((err: unknown) => {
                      setPullNote(err instanceof Error ? err.message : "Could not read that link. Type the product instead.");
                    })
                    .finally(() => setPulling(false));
                }}
              >
                {pulling ? "Reading" : "Fetch"}
              </Button>
            </div>
            <p className="text-xs text-muted-foreground">{shopPreviewHint}</p>
          </div>
          {(wish.imageUrl || wish.title || photo.localUrl) && (
            <div className="flex gap-3 rounded-xl border p-3">
              <ProductPicture src={photo.localUrl || wish.imageUrl} />
              <div>
                <p className="text-sm font-medium">{wish.title || "Product"}</p>
                {wish.merchant && <p className="text-xs text-muted-foreground">{wish.merchant}</p>}
                {wish.amount && <p className="text-sm">₹{wish.amount}</p>}
              </div>
            </div>
          )}
          <label className="block text-sm">
            Photo
            <input
              type="file"
              accept="image/jpeg,image/png,image/webp"
              key={photo.generation}
              className="mt-1 block w-full text-sm"
              onChange={(event) => photo.choose(event.target.files?.[0] ?? null)}
            />
          </label>
          {pullNote && <p className="text-sm text-muted-foreground">{pullNote}</p>}
          <div className="space-y-1.5">
            <Label htmlFor="title">Name</Label>
            <Input id="title" value={wish.title} onChange={(event) => setWish({ ...wish, title: event.target.value })} className="h-10" />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="price">Price in rupees</Label>
            <Input id="price" inputMode="decimal" value={wish.amount} onChange={(event) => setWish({ ...wish, amount: event.target.value })} className="h-10" />
          </div>
          <div className="flex gap-2">
            <Button type="button" variant={wish.kind === "EXCLUSIVE" ? "default" : "outline"} className="h-8" onClick={() => setWish({ ...wish, kind: "EXCLUSIVE" })}>One person claims it</Button>
            <Button type="button" variant={wish.kind === "GOAL" ? "default" : "outline"} className="h-8" onClick={() => setWish({ ...wish, kind: "GOAL" })}>Group fund</Button>
          </div>
          <Textarea placeholder="Size, colour, or a note" value={wish.note} onChange={(event) => setWish({ ...wish, note: event.target.value })} />
          {wishError && <p className="text-sm text-destructive">{wishError}</p>}
          <Button
            className="h-10"
            disabled={busy}
            onClick={() => {
              const title = wish.title.trim();
              const amount = Number(wish.amount);
              const amountOk = Number.isInteger(amount) && amount >= 1;
              if (title.length < 2 && !amountOk) {
                setWishError("Add a name and a price.");
                return;
              }
              if (title.length < 2) {
                setWishError("Add a name for the wish.");
                return;
              }
              if (!amountOk) {
                setWishError("Add the price in rupees.");
                return;
              }
              setWishError("");
              void run(async () => {
              const created = await api<{ id: string }>(`/api/occasions/${view.occasion.code}/items`, {
                method: "POST",
                body: JSON.stringify({
                  title: wish.title,
                  amountRupees: Number(wish.amount),
                  note: wish.note,
                  url: wish.url,
                  imageUrl: wish.imageUrl,
                  merchant: wish.merchant,
                  kind: wish.kind,
                }),
              });
              if (photo.file) await uploadItemPhoto(created.id, photo.file);
              photo.reset();
              setWish({ title: "", amount: "", note: "", kind: "EXCLUSIVE", url: "", imageUrl: "", merchant: "" });
              setWishError("");
              setWishOpen(false);
            });
            }}
          >
            Add to the list
          </Button>
        </DialogContent>
      </Dialog>
    </div>
  );
}

function GiftRow({
  item,
  view,
  busy,
  run,
}: {
  item: Item;
  view: View;
  busy: boolean;
  run: (task: () => Promise<void>) => Promise<void>;
}) {
  const selected = item.status === "SELECTED";
  const label = item.youSelected
    ? "You are bringing this"
    : item.claimer
      ? `Being brought by ${item.claimer.displayName}`
      : "Taken";

  return (
    <li className={`gift ${selected ? "is-selected" : ""}`}>
      <div className="gift-card">
        <ProductPicture src={item.imageUrl ?? ""} />
        <div>
          <p className="gift-title font-medium">{item.title}</p>
          <p className="text-sm text-muted-foreground">
            {formatInr(item.amountPaise)}
            {item.merchant ? ` · ${item.merchant}` : ""}
            {item.priority === "MUST" ? " · Must have" : ""}
            {item.withinPot ? " · The pot can cover this" : ""}
          </p>
          {item.note && <p className="text-sm text-muted-foreground">{item.note}</p>}
          {item.url && (
            <a className="text-sm underline-offset-4 hover:underline" href={item.url} target="_blank" rel="noreferrer">
              Open the product
            </a>
          )}
          {selected && <p className="selected-mark">{label}</p>}
        </div>
      </div>
      {view.occasion.status === "OPEN" && !view.isHonoree && (
        selected ? (
          item.youSelected || view.isOrganizer ? (
            <Button variant="ghost" className="h-8" disabled={busy} onClick={() => run(() => api(`/api/items/${item.id}/release`, { method: "POST" }))}>
              Put back
            </Button>
          ) : null
        ) : (
          <Button
            variant="outline"
            className="h-8"
            disabled={busy}
            onClick={() => view.signedIn
              ? run(() => api(`/api/items/${item.id}/claim`, { method: "POST" }))
              : Promise.resolve(window.location.assign(`/login?next=/o/${view.occasion.code}`))}
          >
            I&apos;ll take this
          </Button>
        )
      )}
    </li>
  );
}

function RoleNote({ view }: { view: View }) {
  if (view.selfList) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        This is your list. Add what you would like to receive, then share this page. Friends claim a product so it is not bought twice. You see that it is taken. You do not see who is bringing it.
      </p>
    );
  }
  if (view.isHonoree) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        This list is yours. Add what you would like. You do not need the private link again. Sign in and open this page. You see what is taken, not who is bringing it.
      </p>
    );
  }
  if (view.isOrganizer && view.claimLinkOpen) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        This is the private link for {view.occasion.honoreeName}. Send it to them. Opening it while you are signed in does not make the list yours.
      </p>
    );
  }
  if (view.isOrganizer) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        You organized this. Share this page with people who will give. You can see who claimed each product. {view.occasion.honoreeName} cannot.
        {view.occasion.linkedProfile ? ` Their Uphaar page is linked, so they can open this list while signed in.` : ""}
      </p>
    );
  }
  if (view.canClaimHonoree) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        This private link is for you. Confirm the list is yours. After that, sign in on this page. The link itself is not how you come back.
      </p>
    );
  }
  if (!view.signedIn && view.claimLinkOpen) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        This private link is for {view.occasion.honoreeName}. Sign in once to keep the list on that account. The same address, without the secret, is enough after that.
      </p>
    );
  }
  if (!view.signedIn) {
    return (
      <p className="mt-4 max-w-xl text-sm leading-6">
        Sign in to claim a gift. A taken product stays taken for everyone else.
      </p>
    );
  }
  return (
    <p className="mt-4 max-w-xl text-sm leading-6">
      Claim a product that is still open, or chip in. You can see what you are bringing. You cannot see who else is.
    </p>
  );
}

function formatDay(iso: string) {
  return new Date(`${iso}T00:00:00`).toLocaleDateString("en-IN", {
    day: "numeric",
    month: "long",
    year: "numeric",
  });
}

async function openRazorpay(started: { keyId?: string; orderId?: string; amountPaise: number; contributionId: string }) {
  await loadRazorpay();
  await new Promise<void>((resolve, reject) => {
    const Razorpay = (window as unknown as { Razorpay: new (options: unknown) => { open: () => void } }).Razorpay;
    const checkout = new Razorpay({
      key: started.keyId,
      amount: started.amountPaise,
      currency: "INR",
      order_id: started.orderId,
      name: "Uphaar",
      description: "Chip-in",
      handler: async (response: { razorpay_order_id: string; razorpay_payment_id: string; razorpay_signature: string }) => {
        try {
          await api("/api/payments/razorpay/verify", { method: "POST", body: JSON.stringify(response) });
          resolve();
        } catch (error) {
          reject(error);
        }
      },
      modal: { ondismiss: () => reject(new Error("Payment was closed before it finished.")) },
    });
    checkout.open();
  });
}

function loadRazorpay() {
  if (typeof window === "undefined") return Promise.resolve();
  if ((window as unknown as { Razorpay?: unknown }).Razorpay) return Promise.resolve();
  return new Promise<void>((resolve, reject) => {
    const script = document.createElement("script");
    script.src = "https://checkout.razorpay.com/v1/checkout.js";
    script.onload = () => resolve();
    script.onerror = () => reject(new Error("Could not load Razorpay."));
    document.body.appendChild(script);
  });
}
