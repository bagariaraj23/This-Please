import { santaAction } from "@/lib/santa-route";
import { revealSanta } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "reveal", limit: 10, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    void body;
    await revealSanta(code, viewer);
  });
}
