"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { api } from "@/lib/client";
import { Portrait } from "@/components/portrait";
import { CELEBRATIONS, LIST_KINDS } from "@/lib/money";

type FoundPerson = { handle: string; displayName: string; city: string; hasAvatar: boolean };

type Kind = "GIFTS" | "SWAP" | "FUND";

export function CreateOccasionForm({
  initialKind = "GIFTS",
  initialCelebration = "BIRTHDAY",
  initialSelf = false,
}: {
  initialKind?: Kind;
  initialCelebration?: string;
  initialSelf?: boolean;
}) {
  const router = useRouter();
  const [kind, setKind] = useState<Kind>(initialKind);
  const [celebration, setCelebration] = useState(initialCelebration);
  const [title, setTitle] = useState("");
  const [honoreeName, setHonoreeName] = useState("");
  const [eventAt, setEventAt] = useState("");
  const [note, setNote] = useState("");
  const [potPrivacy, setPotPrivacy] = useState<"NAMED" | "ANONYMOUS">("NAMED");
  const [selfHonoree, setSelfHonoree] = useState(initialSelf);
  const [honoreeEmail, setHonoreeEmail] = useState("");
  const [personQuery, setPersonQuery] = useState("");
  const [people, setPeople] = useState<FoundPerson[]>([]);
  const [linked, setLinked] = useState<FoundPerson | null>(null);
  const [target, setTarget] = useState("");
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);
  const [created, setCreated] = useState<{ code: string; receiverClaimToken: string | null } | null>(null);

  const gifts = kind === "GIFTS";
  const fund = kind === "FUND";

  useEffect(() => {
    if (!gifts || selfHonoree || linked || personQuery.trim().length < 2) {
      setPeople([]);
      return;
    }
    const timer = window.setTimeout(() => {
      void api<{ people: FoundPerson[] }>(`/api/users/search?q=${encodeURIComponent(personQuery.trim())}`)
        .then((result) => setPeople(result.people))
        .catch(() => setPeople([]));
    }, 250);
    return () => window.clearTimeout(timer);
  }, [gifts, selfHonoree, linked, personQuery]);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    setPending(true);
    setError("");
    const occasionType = gifts ? celebration : kind === "SWAP" ? "SECRET_SANTA" : "FUND";
    const who = gifts ? (selfHonoree ? "Me" : honoreeName.trim()) : honoreeName.trim() || (kind === "SWAP" ? "The group" : "The fund");
    try {
      const result = await api<{ code: string; receiverClaimToken: string | null }>("/api/occasions", {
        method: "POST",
        body: JSON.stringify({
          title,
          honoreeName: who,
          honoreeEmail: gifts && !selfHonoree && !linked ? honoreeEmail : undefined,
          linkedHandle: gifts && !selfHonoree ? linked?.handle : undefined,
          occasionType,
          setting: "PERSONAL",
          note,
          eventAt: eventAt || null,
          potPrivacy,
          suggestedRupees: fund ? [500, 1000, 2000] : [500, 1500, 3000],
          targetRupees: fund && target ? Number(target) : null,
          selfHonoree: gifts && selfHonoree,
        }),
      });
      if (result.receiverClaimToken) {
        setCreated(result);
        return;
      }
      router.push(`/o/${result.code}`);
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not create that.");
    } finally {
      setPending(false);
    }
  }

  if (created?.receiverClaimToken && typeof window !== "undefined") {
    const claimLink = `${window.location.origin}/o/${created.code}?claim=${created.receiverClaimToken}`;
    const publicLink = `${window.location.origin}/o/${created.code}`;
    return (
      <div className="mx-auto max-w-xl space-y-5 px-5 pb-20">
        <p className="kicker">Send these separately</p>
        <h1 className="text-5xl">Two links</h1>
        <div className="space-y-2">
          <p className="text-sm font-medium">For the people giving</p>
          <p className="text-sm leading-6 text-muted-foreground">They claim products here. They never see who else claimed one.</p>
          <p className="break-all text-sm text-muted-foreground">{publicLink}</p>
        </div>
        <div className="space-y-2 rounded-2xl border p-4">
          <p className="text-sm font-medium">Only for the person receiving</p>
          <p className="text-sm leading-6 text-muted-foreground">
            Shown once, because Uphaar keeps only a hash of it. They open it, sign in, and confirm the list is theirs. After that they use the public page while signed in. You can make a new private link from the list until they join. Do not open this link in your own signed-in browser if you are not the receiver.
          </p>
          <p className="break-all text-sm">{claimLink}</p>
        </div>
        <Button type="button" className="h-10 px-4" onClick={() => router.push(`/o/${created.code}`)}>
          Open the list
        </Button>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="mx-auto max-w-xl space-y-6 px-5 pb-20">
      <div>
        <p className="kicker">New list</p>
        <h1 className="mt-2 text-5xl">What are people giving?</h1>
        <p className="mt-3 text-sm leading-6 text-muted-foreground">
          A list of products, a swap where each gift is taken once, or a fund people pay into.
        </p>
      </div>
      <div className="grid gap-3">
        {LIST_KINDS.map((option) => (
          <button
            key={option.id}
            type="button"
            onClick={() => setKind(option.id)}
            className={`rounded-2xl border p-4 text-left ${kind === option.id ? "border-foreground bg-card" : "border-border hover:bg-muted"}`}
          >
            <p className="text-sm font-medium">{option.label}</p>
            <p className="mt-1 text-sm leading-6 text-muted-foreground">{option.line}</p>
          </button>
        ))}
      </div>
      {gifts && (
        <fieldset className="space-y-2">
          <legend className="text-sm font-medium">What is the occasion?</legend>
          <div className="flex flex-wrap gap-2">
            {CELEBRATIONS.map((option) => (
              <button
                key={option.id}
                type="button"
                onClick={() => setCelebration(option.id)}
                className={`h-8 rounded-full border px-3 text-sm ${celebration === option.id ? "border-foreground bg-foreground text-background" : "border-border hover:bg-muted"}`}
              >
                {option.label}
              </button>
            ))}
          </div>
        </fieldset>
      )}
      <div className="space-y-1.5">
        <Label htmlFor="title">{fund ? "What is the money for" : "Name the list"}</Label>
        <Input id="title" value={title} onChange={(event) => setTitle(event.target.value)} placeholder={fund ? "The dinner" : celebration === "WISHLIST" ? "Things I would like" : "A birthday"} required className="h-10" />
      </div>
      {gifts && (
        <label className="flex items-center gap-2 text-sm">
          <input type="checkbox" checked={selfHonoree} onChange={(event) => setSelfHonoree(event.target.checked)} />
          This list is for me. I will add what I want.
        </label>
      )}
      {gifts && !selfHonoree && (
        <div className="space-y-2">
          <Label htmlFor="find">Find them on Uphaar</Label>
          {linked ? (
            <div className="flex items-center justify-between gap-3 rounded-2xl border p-3">
              <span className="inline-flex items-center gap-3 text-sm">
                <Portrait small name={linked.displayName} src={linked.hasAvatar ? `/api/users/${linked.handle}/avatar` : ""} />
                <span>
                  <span className="block font-medium">{linked.displayName}</span>
                  <span className="text-muted-foreground">{linked.city || "Their page will be linked"}</span>
                </span>
              </span>
              <button
                type="button"
                className="text-sm underline-offset-4 hover:underline"
                onClick={() => {
                  setLinked(null);
                  setPersonQuery("");
                  setHonoreeName("");
                }}
              >
                Clear
              </button>
            </div>
          ) : (
            <>
              <Input id="find" value={personQuery} onChange={(event) => setPersonQuery(event.target.value)} placeholder="Their name" className="h-10" />
              {people.length > 0 && (
                <ul className="overflow-hidden rounded-2xl border">
                  {people.map((person) => (
                    <li key={person.handle}>
                      <button
                        type="button"
                        className="flex w-full items-center gap-3 px-3 py-2 text-left text-sm hover:bg-muted"
                        onClick={() => {
                          setLinked(person);
                          setHonoreeName(person.displayName);
                          setPeople([]);
                        }}
                      >
                        <Portrait small name={person.displayName} src={person.hasAvatar ? `/api/users/${person.handle}/avatar` : ""} />
                        <span>
                          <span className="block font-medium">{person.displayName}</span>
                          <span className="text-muted-foreground">{person.city || person.handle}</span>
                        </span>
                      </button>
                    </li>
                  ))}
                </ul>
              )}
            </>
          )}
          <p className="text-xs text-muted-foreground">
            {linked
              ? "The list links to their page. They open it while signed in. You do not need their email, and it is not shown."
              : "If they are not on Uphaar yet, type their name and email below."}
          </p>
        </div>
      )}
      {(!gifts || !selfHonoree) && !linked && (
        <div className="space-y-1.5">
          <Label htmlFor="who">{gifts ? "Who is it for" : fund ? "Who receives it" : "Group name, optional"}</Label>
          <Input id="who" value={honoreeName} onChange={(event) => setHonoreeName(event.target.value)} placeholder={gifts ? "Their name" : ""} required={gifts && !linked} className="h-10" />
        </div>
      )}
      {gifts && !selfHonoree && !linked && (
        <div className="space-y-1.5">
          <Label htmlFor="email">Their email</Label>
          <Input id="email" type="email" value={honoreeEmail} onChange={(event) => setHonoreeEmail(event.target.value)} required className="h-10" />
          <p className="text-xs text-muted-foreground">They sign in with this email, or with the private link, once. The email is not shown on the list. Leave this off and tick the box above if the gifts are for you.</p>
        </div>
      )}
      {!fund && (
        <div className="space-y-1.5">
          <Label htmlFor="when">Date, if there is one</Label>
          <Input id="when" type="date" value={eventAt} onChange={(event) => setEventAt(event.target.value)} className="h-10" />
        </div>
      )}
      {fund && (
        <div className="space-y-1.5">
          <Label htmlFor="target">Target in rupees, optional</Label>
          <Input id="target" inputMode="numeric" value={target} onChange={(event) => setTarget(event.target.value)} className="h-10" />
        </div>
      )}
      <div className="space-y-1.5">
        <Label htmlFor="note">A note for the group</Label>
        <Textarea id="note" value={note} onChange={(event) => setNote(event.target.value)} placeholder="Sizes, colours, or what not to buy." />
      </div>
      <fieldset className="space-y-3">
        <legend className="text-sm font-medium">Who can see each contribution</legend>
        <PrivacyChoice
          checked={potPrivacy === "NAMED"}
          onSelect={() => setPotPrivacy("NAMED")}
          title="The receiver can see who paid"
          body="Gifters only see the total. A claimed product still shows as taken to everyone."
        />
        <PrivacyChoice
          checked={potPrivacy === "ANONYMOUS"}
          onSelect={() => setPotPrivacy("ANONYMOUS")}
          title="Keep the money anonymous"
          body="Anyone with the link can pay. Nobody sees who paid or how much. Taken products still show as taken."
          anonymous
        />
      </fieldset>
      {error && <p className="text-sm text-destructive">{error}</p>}
      <Button type="submit" disabled={pending} className="h-10 px-4">
        {pending ? "Creating" : "Create the list"}
      </Button>
    </form>
  );
}

function PrivacyChoice({
  checked,
  onSelect,
  title,
  body,
  anonymous = false,
}: {
  checked: boolean;
  onSelect: () => void;
  title: string;
  body: string;
  anonymous?: boolean;
}) {
  return (
    <button
      type="button"
      onClick={onSelect}
      className={`w-full rounded-2xl border p-4 text-left ${anonymous && checked ? "banner-anonymous border-transparent" : checked ? "banner-named border-transparent" : "bg-transparent hover:bg-muted"}`}
    >
      <p className="text-sm font-medium">{checked ? "Selected · " : ""}{title}</p>
      <p className="mt-1 text-sm leading-6 opacity-90">{body}</p>
    </button>
  );
}
