import { buildIcs } from "@/lib/ics";
import { clientAddress, rateLimit } from "@/lib/rate-limit";
import { getPlannerCalendarData } from "@/lib/planner";

/** "Add to calendar". Open to anyone with the link, like the invite preview, and limited per address. */
export async function GET(request: Request, context: { params: Promise<{ code: string }> }) {
  if (!(await rateLimit(`planner-ics:${clientAddress(request) ?? "unknown"}`, 60, 60 * 1000))) return new Response("Too many tries.", { status: 429 });
  const { code } = await context.params;
  const event = await getPlannerCalendarData(code);
  if (!event) return new Response("Not found", { status: 404 });
  const origin = new URL(request.url).origin;
  const ics = buildIcs({ ...event, url: `${origin}/e/${event.code}` });
  return new Response(ics, {
    headers: {
      "content-type": "text/calendar; charset=utf-8",
      "content-disposition": `attachment; filename="${event.code}.ics"`,
      "cache-control": "private, max-age=60",
    },
  });
}
