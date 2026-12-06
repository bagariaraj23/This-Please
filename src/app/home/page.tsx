import Link from "next/link";
import { EmptyHome } from "@/components/empty-home";
import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { listOccasionsFor } from "@/lib/occasions";
import { formatInr, occasionLabel } from "@/lib/money";

export default async function YoursPage() {
  const viewer = await getViewer();
  const [occasions, shelfCount] = viewer
    ? await Promise.all([
        listOccasionsFor(viewer.id),
        prisma.wishlistItem.count({ where: { ownerId: viewer.id, occasionId: null, status: { not: "REMOVED" } } }),
      ])
    : [[], 0];
  const pageIsThin = Boolean(viewer && !viewer.bio && !viewer.likes && !viewer.dislikes && !viewer.giftNote && shelfCount === 0);

  return (
    <main className="mx-auto max-w-3xl px-5 pb-20">
      <p className="kicker">Yours</p>
      <h1 className="mt-2 text-5xl">{viewer ? `Hello, ${viewer.displayName.split(" ")[0]}` : "Your occasions"}</h1>
      {!viewer && (
        <p className="mt-3 text-sm text-muted-foreground">
          <Link href="/login" className="underline underline-offset-4">Sign in</Link> to see the lists you belong to.
        </p>
      )}
      {viewer && occasions.length === 0 ? (
        <EmptyHome pageIsThin={pageIsThin} />
      ) : (
        <ul className="mt-8">
          {occasions.map((occasion) => (
            <li key={occasion.code} className="border-b border-border py-4">
              <Link href={`/o/${occasion.code}`} className="group flex items-baseline justify-between gap-4">
                <span>
                  <span className="display block text-3xl underline-offset-4 group-hover:underline">{occasion.title}</span>
                  <span className="text-sm text-muted-foreground">
                    For {occasion.honoreeName} · {occasionLabel(occasion.occasionType)} · {occasion.potPrivacy === "ANONYMOUS" ? "Anonymous pot" : "Visible to the receiver"}
                  </span>
                </span>
                <span className="text-sm">{formatInr(occasion.totalPaise)}</span>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {viewer && occasions.length > 0 && (
        <p className="mt-8 text-sm text-muted-foreground">
          <Link href={`/u/${viewer.handle}`} className="underline underline-offset-4">Your page</Link>
          {shelfCount > 0 ? ` has ${shelfCount} ${shelfCount === 1 ? "thing" : "things"} you’d love.` : " is where friends read what you like."}
        </p>
      )}
      {viewer && occasions.length > 0 && (
        <Link href="/occasions/new" className="mt-6 inline-flex h-10 items-center rounded-lg bg-primary px-4 text-sm font-medium text-primary-foreground">
          Start another list
        </Link>
      )}
    </main>
  );
}
