export const dynamic = "force-dynamic";

import { requireAdmin } from "@/lib/require-admin";
import { loadRecords, serverError } from "@/lib/server/records";
import { ehdiSteps } from "@/lib/analytics";

/** One child's complete record: screenings, visits, referrals, EHDI status. */
export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const { id } = await params;
    if (!id) return Response.json({ error: "Missing child ID" }, { status: 400 });

    const { children, screenings, referrals, followups } = await loadRecords({ withTrials: true });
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
