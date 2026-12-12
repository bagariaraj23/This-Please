import { notFound, redirect } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { getPlannerView } from "@/lib/planner";
import { listOccasionsFor } from "@/lib/occasions";
import { PlannerForm } from "@/components/planner-form";

export const metadata = { title: "Edit event — Uphaar" };

export default async function EditEventPage({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  const viewer = await getViewer();
  if (!viewer) redirect(`/login?next=${encodeURIComponent(`/e/${code}/edit`)}`);
  const view = await getPlannerView(code, viewer).catch(() => null);
  if (!view || !view.isOrganizer) notFound();
  const lists = await listOccasionsFor(viewer.id);
  return (
    <main className="px-5 pb-24">
      <PlannerForm
        giftLists={lists.map((l) => ({ code: l.code, title: l.title }))}
        initial={{
          code: view.code,
          kind: view.kind,
          title: view.title,
          startsAt: view.startsAt,
          endsAt: view.endsAt ?? "",
          venue: view.venue,
          description: view.description,
          capacity: view.capacity ? String(view.capacity) : "",
          dressCode: view.dressCode,
          showGuestList: view.showGuestList,
          giftListCode: view.giftList?.code ?? "",
        }}
      />
    </main>
  );
}
