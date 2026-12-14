export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";
import { addMonths, attentionItems } from "@/lib/analytics";
import type { OverviewData, ResultLevel } from "@/lib/types";

/** Home page: headline numbers, the to-do list and the latest screening reports. */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { users, ashas, children, screenings, referrals, followups } = scopeRecords(await loadRecords(), auth);
    const now = new Date();
    const startOfMonth = new Date(now.getFullYear(), now.getMonth(), 1);
    const thirtyDaysAgo = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);

    // Per child (not per screening — repeat tests must not count twice).
    const statusCounts: Record<ResultLevel, number> = { pass: 0, monitor: 0, refer: 0, new: 0 };
    children.forEach((c) => statusCounts[c.status]++);
    const referTested = children.filter(
      (c) =>
        c.status === "refer" &&
        c.latestReferral != null &&
        (c.latestReferral.outcome != null || c.latestReferral.status === "tested" || c.latestReferral.status === "resolved"),
    ).length;

    // EHDI goal 1: screened by 1 month of age (babies already older than 1 month).
    const firstScreening = new Map<string, string>();
    for (const s of screenings) {
      if (!s.date) continue;
      const cur = firstScreening.get(s.childId);
      if (!cur || s.date < cur) firstScreening.set(s.childId, s.date);
    }
    let eligible = 0;
    let by1Month = 0;
    for (const c of children) {
      if (!c.dob) continue;
      const deadline = addMonths(c.dob, 1);
      if (deadline > now) continue;
      eligible++;
      const first = firstScreening.get(c.childId);
      if (first && new Date(first) <= deadline) by1Month++;
    }

    const attention = attentionItems(children, referrals, followups, now);
    const hearingLossChildren = new Set(referrals.filter((r) => r.outcome === "hearing_loss").map((r) => r.childId));

    // Newest first already; drop answers and trial data the list does not need.
    const latest = screenings.slice(0, 6).map(({ q, b, ...s }) => ({
      ...s,
      q: q ? { score: q.score, pct: q.pct, age: q.age } : undefined,
      b: b ? { outcome: b.outcome, aiAgree: b.aiAgree, consent: b.consent } : undefined,
    }));

    const data: OverviewData = {
      totals: {
        children: children.length,
        screened: children.filter((c) => c.lastScreening).length,
        notScreened: statusCounts.new,
        screenedBy1Month: by1Month,
        eligibleFor1Month: eligible,
        statusCounts,
        referTested,
        pendingReferrals: referrals.filter((r) => r.status === "pending").length,
        staleReferrals: referrals.filter((r) => r.status === "pending" && r.daysOpen >= 14).length,
        diagnosisOverdue: attention.filter((a) => a.kind === "diagnosisOverdue").length,
        hearingLossConfirmed: hearingLossChildren.size,
        overdueVisits: followups.filter((f) => f.isOverdue).length,
        ashas: ashas.length,
        activeAshas30d: new Set(
          screenings
            .filter((s) => s.conductedByRole === "asha" && s.date && new Date(s.date) >= thirtyDaysAgo)
            .map((s) => s.conductedBy),
        ).size,
        screeningsThisMonth: screenings.filter((s) => s.date && new Date(s.date) >= startOfMonth).length,
        // Administrators only (viewers do not see parents' accounts).
        deletionRequests:
          auth.role === "admin" ? [...users.values()].filter((u) => u.role === "parent" && u.deletionRequestedAt).length : 0,
      },
      attention: attention.slice(0, 50),
      latest,
      generatedAt: now.toISOString(),
    };
    return Response.json(data);
  } catch (err) {
    return serverError("api/stats", err);
  }
}
