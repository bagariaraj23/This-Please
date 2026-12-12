import { redirect } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { listOccasionsFor } from "@/lib/occasions";
import { PlannerForm } from "@/components/planner-form";

export const metadata = { title: "Plan an event — Uphaar" };

export default async function NewEventPage() {
  const viewer = await getViewer();
  if (!viewer) redirect("/login?next=/events/new");
  const lists = await listOccasionsFor(viewer.id);
  return (
    <main className="px-5 pb-24">
      <PlannerForm giftLists={lists.map((l) => ({ code: l.code, title: l.title }))} />
    </main>
  );
}
