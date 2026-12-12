import { appleAppSiteAssociation } from "@/lib/app-links";

export const dynamic = "force-dynamic";

export function GET() {
  return Response.json(appleAppSiteAssociation(), { headers: { "cache-control": "public, max-age=3600", "content-type": "application/json" } });
}
