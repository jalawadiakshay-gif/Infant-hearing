export const dynamic = "force-dynamic";

import { requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";
import { indicators } from "@/lib/analytics";
import { visitWorkerUid } from "@/lib/asha-assign";
import type { ReportData } from "@/lib/types";

/**
 * Programme report for a period.
 *   ?from=YYYY-MM-DD&to=YYYY-MM-DD   (both inclusive)
 * Defaults to the current month.
 */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;

  const url = new URL(req.url);
  const now = new Date();
  const parse = (v: string | null) => {
    if (!v || !/^\d{4}-\d{2}-\d{2}$/.test(v)) return null;
    const [y, m, d] = v.split("-").map(Number);
    const date = new Date(y, m - 1, d);
    return Number.isNaN(date.getTime()) ? null : date;
  };
  const from = parse(url.searchParams.get("from")) ?? new Date(now.getFullYear(), now.getMonth(), 1);
  const toInclusive = parse(url.searchParams.get("to")) ?? new Date(now.getFullYear(), now.getMonth() + 1, 0);
  if (toInclusive < from) return Response.json({ error: "The end date is before the start date" }, { status: 400 });
  const to = new Date(toInclusive.getFullYear(), toInclusive.getMonth(), toInclusive.getDate() + 1);

  try {
    const { ashas, children, screenings, referrals, followups } = scopeRecords(await loadRecords(), auth);

    const overall = indicators(from, to, children, screenings, referrals, followups);

    // By district (of the ASHA worker who looks after the baby).
    const districtOf = new Map(children.map((c) => [c.childId, c.district ?? "Not recorded"]));
    const districts = [...new Set(children.map((c) => c.district ?? "Not recorded"))];
    const byDistrict = districts
      .map((district) => {
        const ids = new Set(children.filter((c) => (c.district ?? "Not recorded") === district).map((c) => c.childId));
        return {
          district,
          ...indicators(
            from,
            to,
            children.filter((c) => ids.has(c.childId)),
            screenings.filter((s) => ids.has(s.childId)),
            referrals.filter((r) => ids.has(r.childId)),
            followups.filter((f) => ids.has(f.childId)),
          ),
        };
      })
      .filter((d) => d.registered + d.screenings + d.referralsMade + d.visitsCompleted > 0)
      .sort((a, b) => b.screenings - a.screenings);

    // By ASHA worker (her registrations, her screenings, her referrals, the
    // visits she owns or closed — also for babies assigned to her).
    const byAsha = ashas
      .map((a) => ({
        uid: a.uid,
        name: a.name,
        ashaId: a.ashaId ?? null,
        district: a.district ?? null,
        ...indicators(
          from,
          to,
          children.filter((c) => c.createdBy === a.uid),
          screenings.filter((s) => s.conductedBy === a.uid),
          referrals.filter((r) => r.ashaId === a.uid),
          followups.filter((f) => visitWorkerUid(f) === a.uid),
          { allScreenings: screenings, allChildren: children },
        ),
      }))
      .sort((a, b) => b.screenings - a.screenings || a.name.localeCompare(b.name));

    const inRange = (iso: string | null) => !!iso && new Date(iso) >= from && new Date(iso) < to;
    const fmt = (d: Date) => d.toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" });
    const data: ReportData = {
      period: { from: from.toISOString(), to: toInclusive.toISOString(), label: `${fmt(from)} – ${fmt(toInclusive)}` },
      indicators: overall,
      byDistrict,
      byAsha,
      referrals: referrals.filter((r) => inRange(r.date)).map((r) => ({ ...r, district: districtOf.get(r.childId) ?? r.district })),
      generatedAt: now.toISOString(),
    };
    return Response.json(data);
  } catch (err) {
    return serverError("api/reports", err);
  }
}
