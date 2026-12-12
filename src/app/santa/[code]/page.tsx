import { redirect } from "next/navigation";
import { normalizeSantaCode } from "@/lib/santa-draw";

/** The short link is /s/CODE. This keeps /santa/CODE working too. */
export default async function SantaCodeRedirect({ params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  redirect(`/s/${normalizeSantaCode(code)}`);
}
