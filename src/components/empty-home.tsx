import Link from "next/link";

const starters = [
  {
    href: "/occasions/new?kind=GIFTS&occasion=WISHLIST&for=me",
    title: "Your own list",
    line: "Things you would like, in one place you can share.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=BIRTHDAY",
    title: "Birthday",
    line: "A list for the person whose day it is.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=WEDDING",
    title: "Wedding",
    line: "What the couple actually wants.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=FAREWELL",
    title: "Farewell",
    line: "One link for the people saying goodbye.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=ANNIVERSARY",
    title: "Anniversary",
    line: "A list for the pair, not a surprise pile.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=NEW_BABY",
    title: "New baby",
    line: "Useful things, claimed once.",
  },
  {
    href: "/occasions/new?kind=GIFTS&occasion=HOUSEWARMING",
    title: "Housewarming",
    line: "What the new home still needs.",
  },
  {
    href: "/occasions/new?kind=SWAP",
    title: "A swap",
    line: "Everyone brings one thing. Names stay off the gifts.",
  },
  {
    href: "/occasions/new?kind=FUND",
    title: "A fund",
    line: "Chip in toward one goal.",
  },
] as const;

export function EmptyHome({ pageIsThin }: { pageIsThin: boolean }) {
  return (
    <section className="mx-auto mt-6 max-w-2xl">
      <div className="empty-stage">
        <div className="empty-gift" aria-hidden />
        <h2 className="mt-5 text-3xl">Nothing planned yet</h2>
        <p className="mx-auto mt-2 max-w-md text-sm leading-6 text-muted-foreground">
          Start with your own list, or pick the occasion you are organizing. People claim a gift once, so it is not bought twice.
        </p>
        <Link
          href="/occasions/new?kind=GIFTS&occasion=WISHLIST&for=me"
          className="mt-5 inline-flex h-10 items-center rounded-lg bg-primary px-4 text-sm font-medium text-primary-foreground"
        >
          Make your own list
        </Link>
      </div>
      <ul className="mt-8 grid gap-3 sm:grid-cols-2">
        {starters.map((starter) => (
          <li key={starter.href}>
            <Link href={starter.href} className="block h-full rounded-2xl border border-border bg-card p-4 text-left hover:border-foreground">
              <span className="block text-sm font-medium">{starter.title}</span>
              <span className="mt-1 block text-sm leading-6 text-muted-foreground">{starter.line}</span>
            </Link>
          </li>
        ))}
      </ul>
      {pageIsThin && (
        <p className="mt-6 text-center text-sm text-muted-foreground">
          <Link href="/me" className="underline underline-offset-4">Fill in your page</Link>
          {" "}so friends can read what you like before anyone plans a day.
        </p>
      )}
    </section>
  );
}
