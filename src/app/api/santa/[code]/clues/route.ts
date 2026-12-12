import { santaAction } from "@/lib/santa-route";
import { ValidationError } from "@/lib/errors";
import { sendSantaClue } from "@/lib/santa";

export async function POST(request: Request, context: { params: Promise<{ code: string }> }) {
  return santaAction(request, context, { name: "clues", limit: 30, windowMs: 3600000 }, async ({ viewer, code, body }) => {
    const text = typeof body.text === "string" ? body.text : "";
    if (!text.trim()) throw new ValidationError("Write a short clue.");
    await sendSantaClue(code, viewer, text);
  });
}
