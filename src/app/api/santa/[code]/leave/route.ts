import { santaAction } from "@/lib/santa-route";
import { leaveSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "leave", limit: 20, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    void body;
    await leaveSanta(code, viewer);
  });
}
