import { redirect } from "next/navigation";
import { normalizeSantaCode } from "@/lib/santa-draw";

/** The short link is /e/CODE. This keeps /events/CODE working too. */
export default async function EventCodeRedirect({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  redirect(`/e/${normalizeSantaCode(code)}`);
}
