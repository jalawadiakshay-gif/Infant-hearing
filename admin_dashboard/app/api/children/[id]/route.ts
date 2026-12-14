export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";
import { ehdiSteps } from "@/lib/analytics";

/** One child's complete record: screenings, visits, referrals, EHDI status. */
export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { id } = await params;
    if (!id) return Response.json({ error: "Missing child ID" }, { status: 400 });

    const { children, screenings, referrals, followups } = scopeRecords(await loadRecords({ withTrials: true }), auth);
    const child = children.find((c) => c.childId === id);
    if (!child) return Response.json({ error: "Child not found" }, { status: 404 });

    const childReferrals = referrals.filter((r) => r.childId === id);
    return Response.json({
      child,
      screenings: screenings.filter((s) => s.childId === id),
      referrals: childReferrals,
      followups: followups.filter((f) => f.childId === id),
      ehdi: ehdiSteps(child, childReferrals),
    });
  } catch (err) {
    return serverError("api/children/[id]", err);
  }
}
