import { redirect } from "next/navigation";
import { getViewer } from "@/lib/auth";
import { SantaCreateForm } from "@/components/santa-create-form";

export const metadata = { title: "New Secret Santa — Uphaar" };

export default async function NewSantaPage() {
  if (!(await getViewer())) redirect("/login?next=/santa/new");
  return (
    <main className="px-5 pb-24">
      <SantaCreateForm />
    </main>
  );
}
