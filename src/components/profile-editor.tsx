"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Toast } from "@/components/ui/toast";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { api } from "@/lib/client";
import { BIRTHDAY_MONTHS } from "@/lib/profile";
import { shopPreviewHint } from "@/lib/shop-copy";
import { formatInr } from "@/lib/money";
import type { ShelfWish } from "@/components/shelf";
import { SignInMethods } from "@/components/sign-in-methods";
import { Portrait } from "@/components/portrait";
import { ProductPicture, uploadItemPhoto, useLocalPhoto } from "@/components/product-picture";

type User = {
  displayName: string;
  handle: string;
  email: string;
  bio: string;
  likes: string;
  dislikes: string;
  sizes: string;
  city: string;
  giftNote: string;
  birthdayDay: number | null;
  birthdayMonth: number | null;
  hasAvatar: boolean;
  listed: boolean;
  hasPassword?: boolean;
  googleLinked?: boolean;
};

export function ProfileEditor({ user, wishes }: { user: User; wishes: ShelfWish[] }) {
  const router = useRouter();
  const [form, setForm] = useState(user);
  const [photoTick, setPhotoTick] = useState(0);
  const [wish, setWish] = useState({ title: "", amount: "", note: "", url: "", imageUrl: "", merchant: "" });
  const photo = useLocalPhoto();
  const [pulling, setPulling] = useState(false);
  const [pullNote, setPullNote] = useState("");
  const [saving, setSaving] = useState(false);
  const [photoBusy, setPhotoBusy] = useState(false);
  const [shelfBusy, setShelfBusy] = useState(false);
  const [shelfError, setShelfError] = useState("");
  const toast = Toast.useToastManager();
  const [shelfNote, setShelfNote] = useState("");
  const [error, setError] = useState("");

  function set<K extends keyof User>(key: K, value: User[K]) {
    setForm((current) => ({ ...current, [key]: value }));
  }

  const portrait = form.hasAvatar ? `/api/users/${form.handle}/avatar?v=${photoTick}` : "";

  return (
    <div className="mx-auto grid max-w-5xl gap-12 px-5 pb-20 lg:grid-cols-[minmax(0,1fr)_minmax(0,0.9fr)]">
      <form
        className="space-y-4"
        onSubmit={async (event) => {
          event.preventDefault();
          setError("");
          setSaving(true);
          try {
            await api("/api/users/me", {
              method: "PATCH",
              body: JSON.stringify({
                displayName: form.displayName,
                bio: form.bio,
                likes: form.likes,
                dislikes: form.dislikes,
                sizes: form.sizes,
                city: form.city,
                giftNote: form.giftNote,
                birthdayDay: form.birthdayDay,
                birthdayMonth: form.birthdayMonth,
                listed: form.listed,
              }),
            });
            toast.add({
              title: "Saved",
              description: "Friends can read this on your page, even when you have no list.",
            });
            router.refresh();
          } catch (err) {
            setError(err instanceof Error ? err.message : "Could not save.");
          } finally {
            setSaving(false);
          }
        }}
      >
        <p className="kicker">Edit your page</p>
        <h1 className="text-5xl">What friends should know</h1>
        <p className="text-sm leading-6 text-muted-foreground">
          This is the form.{" "}
          <Link href={`/u/${form.handle}`} className="underline underline-offset-4">See your page</Link>{" "}
          is what you send, with your picture, what you like, and the things you would love.
        </p>
        <div className="flex items-center gap-4">
          <Portrait name={form.displayName} src={portrait} />
          <div className="space-y-2">
            <Label htmlFor="photo">Picture</Label>
            <Input
              id="photo"
              type="file"
              accept="image/jpeg,image/png,image/webp"
              className="h-10"
              disabled={photoBusy}
              onChange={async (event) => {
                const file = event.target.files?.[0];
                event.target.value = "";
                if (!file) return;
                if (file.size > 1_200_000) {
                  setError("Use a picture under 1.2 MB.");
                  return;
                }
                setError("");
                setPhotoBusy(true);
                const body = new FormData();
                body.set("photo", file);
                try {
                  const response = await fetch("/api/users/me/avatar", { method: "POST", body });
                  const payload = (await response.json().catch(() => null)) as { error?: string } | null;
                  if (!response.ok) throw new Error(payload?.error || "Could not save that picture.");
                  setForm((current) => ({ ...current, hasAvatar: true }));
                  setPhotoTick(Date.now());
                } catch (err) {
                  setError(err instanceof Error ? err.message : "Could not save that picture.");
                } finally {
                  setPhotoBusy(false);
                }
              }}
            />
            {photoBusy && (
              <p role="status" aria-live="polite" className="flex items-center gap-2 text-sm text-muted-foreground">
                <span className="size-3.5 shrink-0 animate-spin rounded-full border-2 border-foreground/15 border-t-foreground" aria-hidden />
                Uploading your picture…
              </p>
            )}
            {form.hasAvatar && (
              <button
                type="button"
                className="text-sm text-muted-foreground underline-offset-4 hover:underline"
                onClick={async () => {
                  await api("/api/users/me/avatar", { method: "DELETE" });
                  setForm((current) => ({ ...current, hasAvatar: false }));
                  setPhotoTick(Date.now());
                }}
              >
                Remove picture
              </button>
            )}
          </div>
        </div>
        <p className="text-sm text-muted-foreground">
          <Link href={`/u/${form.handle}`} className="underline underline-offset-4">/u/{form.handle}</Link>
          {" · "}
          {form.email}
        </p>
        <SignInMethods email={form.email} hasPassword={Boolean(form.hasPassword)} googleLinked={Boolean(form.googleLinked)} />
        <Field label="Name" value={form.displayName} onChange={(value) => set("displayName", value)} />
        <Field label="City" value={form.city} onChange={(value) => set("city", value)} placeholder="Pune" />
        <div className="grid grid-cols-2 gap-3">
          <div className="space-y-1.5">
            <Label htmlFor="month">Birthday month</Label>
            <select
              id="month"
              className="h-10 w-full rounded-md border border-input bg-transparent px-3 text-sm"
              value={form.birthdayMonth ?? ""}
              onChange={(event) => set("birthdayMonth", event.target.value ? Number(event.target.value) : null)}
            >
              <option value="">Skip</option>
              {BIRTHDAY_MONTHS.map((month, index) => (
                <option key={month} value={index + 1}>{month}</option>
              ))}
            </select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="day">Day</Label>
            <select
              id="day"
              className="h-10 w-full rounded-md border border-input bg-transparent px-3 text-sm"
              value={form.birthdayDay ?? ""}
              onChange={(event) => set("birthdayDay", event.target.value ? Number(event.target.value) : null)}
            >
              <option value="">Skip</option>
              {Array.from({ length: 31 }, (_, index) => (
                <option key={index + 1} value={index + 1}>{index + 1}</option>
              ))}
            </select>
          </div>
        </div>
        <p className="text-xs text-muted-foreground">Month and day only. The year stays off the page, and Uphaar does not send a reminder.</p>
        <label className="flex items-start gap-2 text-sm">
          <input type="checkbox" className="mt-1" checked={form.listed} onChange={(event) => set("listed", event.target.checked)} />
          <span>
            Also show my page to people I don’t share a list with
            <span className="mt-1 block text-xs text-muted-foreground">People you already share a list with can see it either way. The direct link still works when this is off.</span>
          </span>
        </label>
        <Area label="A little about you" value={form.bio} onChange={(value) => set("bio", value)} placeholder="I cook on Sundays and read on the train." />
        <Area label="Likes" value={form.likes} onChange={(value) => set("likes", value)} placeholder="Black coffee, linen, paper books" />
        <Area label="Please don’t get me" value={form.dislikes} onChange={(value) => set("dislikes", value)} placeholder="Mugs, scented candles, anything with a logo" />
        <Field label="Sizes" value={form.sizes} onChange={(value) => set("sizes", value)} placeholder="Shirt M, shoes 8" />
        <Area label="What a good gift looks like" value={form.giftNote} onChange={(value) => set("giftNote", value)} placeholder="Something I would use this month. Not a surprise party." />
        {error && <p className="text-sm text-destructive">{error}</p>}
        <div className="flex flex-wrap gap-2">
          <Button type="submit" className="h-10" disabled={saving}>
            {saving ? "Saving…" : "Save"}
          </Button>
          <Button
            type="button"
            variant="ghost"
            className="h-10"
            onClick={async () => {
              await api("/api/auth/logout", { method: "POST" });
              router.push("/");
              router.refresh();
            }}
          >
            Sign out
          </Button>
        </div>
      </form>

      <section className="space-y-4">
        <p className="kicker">On your shelf</p>
        <h2 className="text-4xl">Things I’d love</h2>
        <p className="text-sm leading-6 text-muted-foreground">
          Paste a shop link or type the product. When the shop sends a picture, it is kept here. When it does not, add a photo of your own. These stay on your page. They do not start a list, and friends see when one is taken, not who is bringing it.
        </p>
        <div className="flex gap-2">
          <Input
            value={wish.url}
            onChange={(event) => setWish({ ...wish, url: event.target.value })}
            placeholder="A Blinkit, Flipkart, Amazon, or Zepto link"
            className="h-10"
          />
          <Button
            type="button"
            variant="outline"
            className="h-10"
            disabled={pulling || !wish.url}
            onClick={() => {
              setPulling(true);
              setPullNote("");
              void api<{ title: string; imageUrl: string; amountRupees: number | null; merchant: string; url?: string; detail?: string }>("/api/unfurl", {
                method: "POST",
                body: JSON.stringify({ url: wish.url }),
              })
                .then((product) => {
                  setShelfError("");
                  setWish((current) => ({
                    ...current,
                    title: product.title || current.title,
                    url: product.url || current.url,
                    imageUrl: product.imageUrl || "",
                    merchant: product.merchant || "",
                    amount: product.amountRupees ? String(product.amountRupees) : current.amount,
                  }));
                  setPullNote(product.detail || (product.imageUrl ? "Filled in from the link, including the photo." : product.amountRupees ? "Filled in from the link." : "Got the name. Add the price in rupees."));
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
        {(wish.imageUrl || wish.title || photo.localUrl) && (
          <div className="flex gap-3 rounded-xl border p-3">
            <ProductPicture src={photo.localUrl || wish.imageUrl} />
            <div>
              <p className="text-sm font-medium">{wish.title || "Product"}</p>
              {wish.merchant && <p className="text-xs text-muted-foreground">{wish.merchant}</p>}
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
        <p className="text-xs text-muted-foreground">JPEG, PNG, or WebP, under 1.2 MB. Use this when the shop does not send a thumbnail.</p>
        {pullNote && <p className="text-sm text-muted-foreground">{pullNote}</p>}
        <Field label="Name" value={wish.title} onChange={(value) => setWish({ ...wish, title: value })} />
        <Field label="Price in rupees" value={wish.amount} onChange={(value) => { setShelfError(""); setWish({ ...wish, amount: value }); }} />
        <Area label="Note" value={wish.note} onChange={(value) => setWish({ ...wish, note: value })} placeholder="The matte black one" />
        <Button
          type="button"
          variant="outline"
          className="h-10"
          disabled={shelfBusy}
          onClick={async () => {
            const title = wish.title.trim();
            const amount = Number(wish.amount);
            const amountOk = Number.isInteger(amount) && amount >= 1;
            if (title.length < 2 && !amountOk) {
              setShelfError("Add a name and a price for the wish.");
              return;
            }
            if (title.length < 2) {
              setShelfError("Add a name for the wish.");
              return;
            }
            if (!amountOk) {
              setShelfError("Add the price in rupees.");
              return;
            }
            setShelfError("");
            setShelfBusy(true);
            try {
              const created = await api<{ wish: { id: string } }>("/api/users/me/wishes", {
                method: "POST",
                body: JSON.stringify({
                  title: wish.title,
                  amountRupees: Number(wish.amount),
                  note: wish.note,
                  url: wish.url,
                  imageUrl: wish.imageUrl,
                  merchant: wish.merchant,
                }),
              });
              if (photo.file) await uploadItemPhoto(created.wish.id, photo.file);
              setWish({ title: "", amount: "", note: "", url: "", imageUrl: "", merchant: "" });
              photo.reset();
              setPullNote("");
              setShelfNote("Added to your shelf.");
              router.refresh();
            } catch (err) {
              setShelfError(err instanceof Error ? err.message : "Could not add that.");
            } finally {
              setShelfBusy(false);
            }
          }}
        >
          {shelfBusy ? "Adding…" : "Add to my shelf"}
        </Button>
        {shelfError && <p className="text-sm text-destructive">{shelfError}</p>}
        {shelfNote && <p className="text-sm">{shelfNote}</p>}
        <ul>
          {wishes.map((item) => (
            <li key={item.id} className="gift">
              <div className="gift-card">
                <ProductPicture src={item.imageUrl} />
                <div>
                  <p className="font-medium">{item.title}</p>
                  <p className="text-sm text-muted-foreground">
                    {formatInr(item.amountPaise)}
                    {item.merchant ? ` · ${item.merchant}` : ""}
                    {item.status === "CLAIMED" ? " · Taken" : ""}
                  </p>
                </div>
              </div>
              <Button
                type="button"
                variant="ghost"
                className="h-8"
                onClick={async () => {
                  await api(`/api/users/me/wishes/${item.id}`, { method: "DELETE" });
                  router.refresh();
                }}
              >
                Remove
              </Button>
            </li>
          ))}
          {wishes.length === 0 && <li className="text-sm text-muted-foreground">Your shelf is empty. A link from a shop is enough to start it.</li>}
        </ul>
      </section>
    </div>
  );
}

function Field({
  label,
  value,
  onChange,
  placeholder,
}: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
}) {
  return (
    <div className="space-y-1.5">
      <Label>{label}</Label>
      <Input value={value} placeholder={placeholder} onChange={(event) => onChange(event.target.value)} className="h-10" />
    </div>
  );
}

function Area({
  label,
  value,
  onChange,
  placeholder,
}: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
}) {
  return (
    <div className="space-y-1.5">
      <Label>{label}</Label>
      <Textarea value={value} placeholder={placeholder} onChange={(event) => onChange(event.target.value)} />
    </div>
  );
}
