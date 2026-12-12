import { assetLinks } from "@/lib/app-links";

export const dynamic = "force-dynamic";

export function GET() {
  return Response.json(assetLinks(), { headers: { "cache-control": "public, max-age=3600" } });
}
