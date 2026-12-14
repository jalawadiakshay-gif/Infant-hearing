// Programme logic shared by the API routes. Mirrors the Flutter app
// (core/clinical/ehdi_timeline.dart, work_alerts.dart, monthly_report.dart)
// so the dashboard and the field app always agree.
import type {
  AttentionItem,
  ChildRow,
  EhdiStep,
  FollowupRow,
  ProgrammeIndicators,
  ReferralRow,
  ResultLevel,
  RiskFlag,
  ScreeningRow,
} from "./types";

const DAY = 24 * 60 * 60 * 1000;

export function normalizeResult(r: unknown): ResultLevel {
  // Same values as ResultLevel.of() in the app (core/clinical/result_level.dart).
  switch (typeof r === "string" ? r.trim().toLowerCase() : "") {
    case "pass":
    case "low":
    case "favorablehearingresponse":
      return "pass";
    case "monitor":
    case "medium":
      return "monitor";
    case "refer":
    case "high":
    case "suspectedhearingloss":
      return "refer";
    default:
      return "new";
  }
}

export function normalizeGender(g: unknown): "M" | "F" | "O" | "" {
  const s = typeof g === "string" ? g.trim().toLowerCase() : "";
  if (s === "m" || s === "male") return "M";
  if (s === "f" || s === "female") return "F";
  if (s === "") return "";
  return "O";
}

/** Birth-history risk indicators recorded at registration (JCIH subset). */
export function riskFlags(c: { nicu: boolean; nicuDays: number | null; gestationalAge: number | null; birthWeight: number | null }): RiskFlag[] {
  const flags: RiskFlag[] = [];
  if (c.nicu) flags.push(c.nicuDays != null && c.nicuDays > 5 ? "nicu5" : "nicu");
  if (c.gestationalAge != null && c.gestationalAge > 0 && c.gestationalAge < 37) flags.push("preterm");
  if (c.birthWeight != null && c.birthWeight > 0) {
    if (c.birthWeight < 1.5) flags.push("vlbw");
    else if (c.birthWeight < 2.5) flags.push("lbw");
  }
  return flags;
}

export function addMonths(iso: string, months: number): Date {
  const d = new Date(iso);
  return new Date(d.getFullYear(), d.getMonth() + months, d.getDate());
}

function startOfDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

/** EHDI 1-3-6 timeline for one child (see the app's EhdiTimeline). */
export function ehdiSteps(child: ChildRow, referrals: ReferralRow[], now = new Date()): EhdiStep[] {
  if (!child.dob) return [];
  const today = now;
  const d1 = addMonths(child.dob, 1);
  const d3 = addMonths(child.dob, 3);
  const d6 = addMonths(child.dob, 6);
  const dueBy = (deadline: Date) => (today > deadline ? "overdue" : "due") as "overdue" | "due";

  const screened = child.lastScreening != null;
  const sorted = [...referrals].sort((a, b) => (b.date ?? "").localeCompare(a.date ?? ""));
  const hearingLoss = sorted.some((r) => r.outcome === "hearing_loss");
  const normal = !hearingLoss && sorted.some((r) => r.outcome === "normal");
  const repeat = sorted[0]?.outcome === "repeat";
  const testedWithoutResult = sorted.some((r) => r.outcome == null && (r.status === "tested" || r.status === "resolved"));

  const s1 = screened ? "done" : dueBy(d1);

  let s3: EhdiStep["state"];
  if (hearingLoss || normal) s3 = "done";
  else if (repeat) s3 = dueBy(d3);
  else if (!screened) s3 = "waiting";
  else if (testedWithoutResult) s3 = "done";
  else if (child.status === "refer") s3 = dueBy(d3);
  else if (child.status === "pass") s3 = "notNeeded";
  else s3 = "waiting";

  let s6: EhdiStep["state"];
  if (hearingLoss) {
    s6 = sorted.some((r) => r.outcome === "hearing_loss" && r.status === "resolved") ? "done" : dueBy(d6);
  } else if (normal || s3 === "notNeeded") s6 = "notNeeded";
  else if (testedWithoutResult && sorted.some((r) => r.status === "resolved")) s6 = "done";
  else s6 = "waiting";

  return [
    { targetMonths: 1, deadline: d1.toISOString(), state: s1 },
    { targetMonths: 3, deadline: d3.toISOString(), state: s3 },
    { targetMonths: 6, deadline: d6.toISOString(), state: s6 },
  ];
}

/** Children who need action now, most urgent first (see the app's WorkAlerts). */
export function attentionItems(
  children: ChildRow[],
  referrals: ReferralRow[],
  followups: FollowupRow[],
  now = new Date(),
): AttentionItem[] {
  const today = startOfDay(now);
  const byId = new Map(children.map((c) => [c.childId, c]));
  const items: AttentionItem[] = [];
  const base = (c: ChildRow) => ({
    childId: c.childId,
    childName: c.name,
    childCode: c.childCode,
    village: c.village,
    ashaName: c.ashaName,
  });

  for (const f of followups) {
    const c = byId.get(f.childId);
    if (!c || f.completed || !f.isOverdue) continue;
    items.push({ kind: "visitOverdue", severity: "high", days: f.daysOverdue, date: f.visitDate, ...base(c) });
  }
  for (const r of referrals) {
    const c = byId.get(r.childId);
    if (!c || r.status !== "pending" || r.daysOpen < 14) continue;
    items.push({ kind: "referralStale", severity: "high", days: r.daysOpen, date: r.date, ...base(c) });
  }

  const refsByChild = new Map<string, ReferralRow[]>();
  for (const r of referrals) refsByChild.set(r.childId, [...(refsByChild.get(r.childId) ?? []), r]);

  for (const c of children) {
    if (!c.dob) continue;
    const refs = refsByChild.get(c.childId) ?? [];
    const at = (m: number) => addMonths(c.dob!, m);
    if (!c.lastScreening && today > at(1)) {
      items.push({
        kind: "notScreened",
        severity: "medium",
        days: Math.floor((today.getTime() - at(1).getTime()) / DAY),
        date: c.dob,
        ...base(c),
      });
      continue;
    }
    const hearingLoss = refs.some((r) => r.outcome === "hearing_loss");
    const diagnosed =
      hearingLoss ||
      refs.some((r) => r.outcome === "normal" || (r.outcome == null && (r.status === "tested" || r.status === "resolved")));
    if (c.status === "refer" && c.lastScreening?.type === "boa" && !diagnosed && today > at(3)) {
      items.push({
        kind: "diagnosisOverdue",
        severity: "high",
        days: Math.floor((today.getTime() - at(3).getTime()) / DAY),
        date: c.dob,
        ...base(c),
      });
    }
    if (hearingLoss && !refs.some((r) => r.outcome === "hearing_loss" && r.status === "resolved") && today > at(6)) {
      items.push({
        kind: "interventionOverdue",
        severity: "high",
        days: Math.floor((today.getTime() - at(6).getTime()) / DAY),
        date: c.dob,
        ...base(c),
      });
    }
  }

  return items.sort((a, b) => (a.severity === b.severity ? b.days - a.days : a.severity === "high" ? -1 : 1));
}

/** Programme indicators for activity inside [from, to). */
/**
 * Programme figures for a period. For one ASHA worker pass her own records,
 * plus every screening and baby in `context`: a baby's first screening then
 * counts for her only when it was hers (not the family's own questionnaire),
 * and the age at screening is known for the babies assigned to her too.
 */
export function indicators(
  from: Date,
  to: Date,
  children: ChildRow[],
  screenings: ScreeningRow[],
  referrals: ReferralRow[],
  followups: FollowupRow[],
  context: { allScreenings?: ScreeningRow[]; allChildren?: ChildRow[] } = {},
): ProgrammeIndicators {
  const inRange = (iso: string | null | undefined) => {
    if (!iso) return false;
    const t = new Date(iso).getTime();
    return t >= from.getTime() && t < to.getTime();
  };
  const periodScreenings = screenings.filter((s) => inRange(s.date));

  // First-ever screening of each baby; counted when it is one of `screenings`.
  const first = new Map<string, ScreeningRow>();
  for (const s of context.allScreenings ?? screenings) {
    if (!s.date) continue;
    const cur = first.get(s.childId);
    if (!cur || s.date < (cur.date ?? "")) first.set(s.childId, s);
  }
  const counted = new Set(screenings.map((s) => s.screeningId));
  const dob = new Map((context.allChildren ?? children).map((c) => [c.childId, c.dob]));
  let firsts = 0;
  let by1 = 0;
  for (const [childId, s] of first) {
    const date = s.date as string;
    if (!counted.has(s.screeningId) || !inRange(date)) continue;
    firsts++;
    const b = dob.get(childId);
    if (b && new Date(date) <= addMonths(b, 1)) by1++;
  }

  const diagnosed = referrals.filter(
    (r) => (r.outcome != null || r.status === "tested" || r.status === "resolved") && inRange(r.updatedAt ?? r.date),
  );
  const completed = followups.filter((f) => f.completed && inRange(f.completedAt));

  return {
    registered: children.filter((c) => inRange(c.createdAt)).length,
    screenedChildren: new Set(periodScreenings.map((s) => s.childId)).size,
    screenings: periodScreenings.length,
    questionnaires: periodScreenings.filter((s) => s.type === "q").length,
    boaTests: periodScreenings.filter((s) => s.type === "boa").length,
    pass: periodScreenings.filter((s) => s.result === "pass").length,
    monitor: periodScreenings.filter((s) => s.result === "monitor").length,
    refer: periodScreenings.filter((s) => s.result === "refer").length,
    firstScreenings: firsts,
    firstScreenedBy1Month: by1,
    referralsMade: referrals.filter((r) => inRange(r.date)).length,
    diagnosesRecorded: diagnosed.length,
    hearingLossConfirmed: diagnosed.filter((r) => r.outcome === "hearing_loss").length,
    visitsCompleted: completed.filter((f) => !f.outcome || f.outcome === "done").length,
    visitsNotPossible: completed.filter((f) => f.outcome === "refused" || f.outcome === "moved").length,
  };
}

export const RISK_LABELS: Record<RiskFlag, string> = {
  nicu: "NICU stay",
  nicu5: "NICU > 5 days",
  preterm: "Preterm",
  lbw: "Low birth weight",
  vlbw: "Very low birth weight",
};

export const PURPOSE_LABELS: Record<string, string> = {
  repeat_q: "Repeat questionnaire",
  boa: "BOA hearing test",
  repeat_boa: "Repeat BOA test",
  audiology: "Check the hospital visit",
  general: "Home visit",
};

export const VISIT_OUTCOME_LABELS: Record<string, string> = {
  done: "Visit done",
  refused: "Family declined",
  moved: "Moved away",
};

export const REFERRAL_STATUS_LABELS: Record<string, string> = {
  pending: "Waiting for appointment",
  scheduled: "Appointment fixed",
  visited: "Visited hospital",
  tested: "Hospital test done",
  resolved: "Closed",
};

export const REFERRAL_OUTCOME_LABELS: Record<string, string> = {
  normal: "Normal hearing",
  hearing_loss: "Hearing loss",
  repeat: "Repeat test needed",
};

export const ALERT_LABELS: Record<AttentionItem["kind"], string> = {
  visitOverdue: "Home visit overdue",
  referralStale: "Waiting 14+ days for a hospital appointment",
  notScreened: "Not screened by 1 month of age",
  diagnosisOverdue: "No hospital test result by 3 months of age",
  interventionOverdue: "No early support by 6 months of age",
};
