import { redirect } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { SantaCreateForm } from "@/components/santa-create-form";
import { getFestivalState } from "@/lib/festival-server";
import { festivalById } from "@/lib/festivals";

export const metadata = { title: "New gift exchange — Uphaar" };

export default async function NewSantaPage() {
  if (!(await getViewer())) redirect("/login?next=/santa/new");
  const state = await getFestivalState();
  const festival = state.festival ?? festivalById("christmas")!;
  return (
    <main className="px-5 pb-24">
      <SantaCreateForm festival={festival} />
    </main>
  );
}
