import Link from "next/link";
import { notFound } from "next/navigation";
import { prisma } from "@/lib/prisma";
import { getViewer } from "@/lib/auth";
import { birthdayLabel } from "@/lib/profile";
import { publicImageUrl } from "@/lib/item-image";
import { safeHttpUrl } from "@/lib/security";
import { profileVisibleTo } from "@/lib/visibility";
import { Shelf } from "@/components/shelf";
import { Portrait } from "@/components/portrait";

export default async function ProfilePage({ params }: { params: Promise<{ handle: string }> }) {
  const { handle } = await params;
  const viewer = await getViewer();
  const user = await prisma.user.findUnique({
    where: { handle },
    select: {
      id: true,
      handle: true,
      displayName: true,
      bio: true,
      likes: true,
      dislikes: true,
      sizes: true,
      city: true,
      giftNote: true,
      birthdayDay: true,
      birthdayMonth: true,
      avatarType: true,
      listed: true,
      items: {
        where: { occasionId: null, status: { not: "REMOVED" } },
        orderBy: { createdAt: "desc" },
        select: {
          id: true,
          title: true,
          url: true,
          imageUrl: true,
          imageType: true,
          merchant: true,
          note: true,
          amountPaise: true,
          status: true,
          claims: { where: { status: "active" }, select: { claimerId: true }, take: 1 },
        },
      },
    },
  });
  if (!user || !(await profileVisibleTo(viewer?.id ?? null, user))) notFound();
  const isSelf = viewer?.id === user.id;
  const birthday = birthdayLabel(user.birthdayDay, user.birthdayMonth);

  return (
    <main className="mx-auto max-w-3xl px-5 pb-20">
      <div className="flex items-end gap-5">
        <Portrait name={user.displayName} src={user.avatarType ? `/api/users/${user.handle}/avatar` : ""} />
        <div>
          <p className="kicker">{[user.city, birthday].filter(Boolean).join(" · ") || "Uphaar"}</p>
          <h1 className="mt-2 text-5xl md:text-6xl">{user.displayName}</h1>
        </div>
      </div>
      {isSelf && (
        <p className="mt-6 text-sm text-muted-foreground">
          This is your page, the one you send.{" "}
          <Link href="/me" className="underline underline-offset-4">Edit it</Link>
        </p>
      )}
      {user.bio ? (
        <p className={`${isSelf ? "mt-3" : "mt-6"} max-w-xl text-lg leading-8`}>{user.bio}</p>
      ) : (
        <p className={`${isSelf ? "mt-3" : "mt-6"} max-w-xl text-sm text-muted-foreground`}>
          {isSelf ? "You haven’t written about yourself yet." : "They haven’t written about themselves yet."}
        </p>
      )}
      <dl className="mt-8 grid gap-6 text-sm sm:grid-cols-2">
        <Fact label="Likes" value={user.likes} empty="Nothing listed." />
        <Fact label="Please don’t" value={user.dislikes} empty="No skips yet." />
        {user.sizes && <Fact label="Sizes" value={user.sizes} empty="" />}
        {user.giftNote && <Fact label="A good gift" value={user.giftNote} empty="" />}
      </dl>
      <h2 className="mt-12 text-4xl">{isSelf ? "Things you’d love" : "Things they’d love"}</h2>
      <p className="mt-2 max-w-xl text-sm leading-6 text-muted-foreground">
        {isSelf
          ? "Not a list for one occasion. When a friend picks something up, it shows as taken, and you do not see who."
          : `Not a list for one occasion. If you pick something up, it shows as taken so nobody buys it twice. ${user.displayName.split(" ")[0]} does not see that it was you.`}
      </p>
      <Shelf
        handle={user.handle}
        mine={isSelf}
        signedIn={Boolean(viewer)}
        wishes={user.items.map((item) => ({
          id: item.id,
          title: item.title,
          url: safeHttpUrl(item.url) ?? "",
          imageUrl: publicImageUrl(item),
          merchant: item.merchant,
          note: item.note,
          amountPaise: item.amountPaise,
          status: item.status,
          youSelected: item.claims[0]?.claimerId === viewer?.id,
        }))}
      />
      {isSelf && (
        <Link href="/me" className="mt-8 inline-flex text-sm underline underline-offset-4">
          Edit this page
        </Link>
      )}
    </main>
  );
}

function Fact({ label, value, empty }: { label: string; value: string; empty: string }) {
  return (
    <div>
      <dt className="kicker">{label}</dt>
      <dd className="mt-1 leading-6">{value || empty}</dd>
    </div>
  );
}
