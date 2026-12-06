import { redirect } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { CreateOccasionForm } from "@/components/create-occasion-form";
import { CELEBRATIONS } from "@/lib/money";

const KINDS = new Set(["GIFTS", "SWAP", "FUND"]);

export default async function NewOccasionPage({
  searchParams,
}: {
  searchParams: Promise<{ kind?: string; occasion?: string; for?: string }>;
}) {
  const viewer = await getViewer();
  const query = await searchParams;
  const params = new URLSearchParams();
  if (query.kind) params.set("kind", query.kind);
  if (query.occasion) params.set("occasion", query.occasion);
  if (query.for) params.set("for", query.for);
  const search = params.toString();
  if (!viewer) redirect(`/login?next=${encodeURIComponent(search ? `/occasions/new?${search}` : "/occasions/new")}`);
  const kind = KINDS.has(query.kind ?? "") ? (query.kind as "GIFTS" | "SWAP" | "FUND") : "GIFTS";
  const celebration = CELEBRATIONS.some((option) => option.id === query.occasion) ? query.occasion! : "BIRTHDAY";
  return (
    <main>
      <CreateOccasionForm initialKind={kind} initialCelebration={celebration} initialSelf={query.for === "me"} />
    </main>
  );
}
