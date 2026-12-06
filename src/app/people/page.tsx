import Link from "next/link";
import { getViewer } from "@/lib/auth";
import { peopleFor } from "@/lib/people";
import { birthdayLabel } from "@/lib/profile";
import { formatInr } from "@/lib/money";
import { Portrait } from "@/components/portrait";
import { PeopleSearch } from "@/components/people-search";
import { ProductPicture } from "@/components/product-picture";

export default async function PeoplePage({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const viewer = await getViewer();
  const { q = "" } = await searchParams;
  if (!viewer) {
    return (
      <main className="mx-auto max-w-3xl px-5 pb-20">
        <p className="kicker">People</p>
        <h1 className="mt-2 text-5xl">What they actually want</h1>
        <p className="mt-3 max-w-xl text-sm leading-6 text-muted-foreground">
          <Link href="/login?next=/people" className="underline underline-offset-4">Sign in</Link> to see what people like, what to skip, and the products they would love to be given.
        </p>
      </main>
    );
  }

  const people = await peopleFor(viewer.id, q);
  const friends = people.filter((person) => person.friend);
  const others = people.filter((person) => !person.friend);

  return (
    <main className="mx-auto max-w-5xl px-5 pb-20">
      <p className="kicker">People</p>
      <h1 className="mt-2 text-5xl">What they actually want</h1>
      <p className="mt-3 max-w-2xl text-sm leading-6 text-muted-foreground">
        Search by a name, a city, or something they wrote that they like. You will see people you already share a list with, and anyone who has turned their page on.{" "}
        <Link href={`/u/${viewer.handle}`} className="underline underline-offset-4">Your page</Link> is the link you send when you want someone to know what to get you.
      </p>
      <PeopleSearch query={q} />
      {people.length === 0 && (
        <p className="mt-10 text-sm text-muted-foreground">
          {q ? "No page matches that." : "Share a list with someone and they show up here. A page stays off this list until that person turns it on."}
        </p>
      )}
      <Group label="People you give with" people={friends} />
      <Group label={friends.length ? "Also on Uphaar" : "On Uphaar"} people={others} />
    </main>
  );
}

function Group({
  label,
  people,
}: {
  label: string;
  people: Awaited<ReturnType<typeof peopleFor>>;
}) {
  if (people.length === 0) return null;
  return (
    <section className="mt-10">
      <h2 className="text-2xl">{label}</h2>
      <ul className="mt-4 grid gap-4 md:grid-cols-2">
        {people.map((person) => {
          const birthday = birthdayLabel(person.birthdayDay, person.birthdayMonth);
          return (
            <li key={person.handle} className="rounded-2xl border p-4">
              <Link href={`/u/${person.handle}`} className="group flex items-center gap-3">
                <Portrait name={person.displayName} src={person.hasAvatar ? `/api/users/${person.handle}/avatar` : ""} />
                <span>
                  <span className="block font-medium underline-offset-4 group-hover:underline">{person.displayName}</span>
                  <span className="text-sm text-muted-foreground">{[person.city, birthday].filter(Boolean).join(" · ")}</span>
                </span>
              </Link>
              {person.bio && <p className="mt-3 text-sm leading-6">{person.bio}</p>}
              <dl className="mt-3 grid gap-2 text-sm">
                {person.likes && <div><dt className="kicker">Likes</dt><dd>{person.likes}</dd></div>}
                {person.dislikes && <div><dt className="kicker">Please don’t</dt><dd>{person.dislikes}</dd></div>}
                {person.giftNote && <div><dt className="kicker">A good gift</dt><dd>{person.giftNote}</dd></div>}
              </dl>
              {person.wishes.length > 0 && (
                <ul className="mt-3 space-y-2">
                  {person.wishes.map((wish) => (
                    <li key={wish.id} className="flex items-center gap-2 text-sm">
                      <ProductPicture src={wish.imageUrl} />
                      <span>
                        <span className="block">{wish.title}</span>
                        <span className="text-muted-foreground">
                          {formatInr(wish.amountPaise)}
                          {wish.merchant ? ` · ${wish.merchant}` : ""}
                          {wish.url ? " · " : ""}
                          {wish.url && (
                            <a href={wish.url} target="_blank" rel="noreferrer" className="underline-offset-4 hover:underline">Open</a>
                          )}
                        </span>
                      </span>
                    </li>
                  ))}
                </ul>
              )}
            </li>
          );
        })}
      </ul>
    </section>
  );
}
