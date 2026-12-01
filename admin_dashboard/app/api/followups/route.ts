export const dynamic = "force-dynamic";

import { requireAdmin } from "@/lib/require-admin";
import { loadRecords, serverError } from "@/lib/server/records";

/** All follow-up visits with child and ASHA names (soonest first). */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const { followups } = await loadRecords();
    return Response.json({ followups, total: followups.length });
  } catch (err) {
    return serverError("api/followups", err);
  }
}
