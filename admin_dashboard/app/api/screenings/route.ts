export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";

/** All screenings with child and examiner names, newest first. */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { screenings } = scopeRecords(await loadRecords(), auth);
    // The list does not need questionnaire answers; keep the payload small.
    const rows = screenings.map(({ q, ...s }) => ({
      ...s,
      q: q ? { score: q.score, pct: q.pct, age: q.age } : undefined,
    }));
    return Response.json({ screenings: rows, total: rows.length });
  } catch (err) {
    return serverError("api/screenings", err);
  }
}
