export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";

/** All follow-up visits with child and ASHA names (soonest first). */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { followups } = scopeRecords(await loadRecords(), auth);
    return Response.json({ followups, total: followups.length });
  } catch (err) {
    return serverError("api/followups", err);
  }
}
