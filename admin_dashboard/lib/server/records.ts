// Server-only data layer: loads Firestore collections with the Admin SDK and
// returns normalised rows joined with child / ASHA names, so no page has to
// show raw document IDs. Used only from API route handlers.
import type { DocumentData, QueryDocumentSnapshot } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";
import { normalizeGender, normalizeResult, riskFlags } from "@/lib/analytics";
import { visitWorkerFor } from "@/lib/visit-reminders";
import type {
  AppUser,
  ChildRow,
  FollowupRow,
  ReferralOutcome,
  ReferralRow,
  ReferralStatus,
  ScreeningRow,
} from "@/lib/types";

const DAY = 24 * 60 * 60 * 1000;

function withoutTrace<T extends { tr?: unknown }>(t: T): Omit<T, "tr"> {
  const copy = { ...t };
  delete copy.tr;
  return copy;
}

/** Firestore Timestamp | Date | string | {_seconds} → ISO string or null. */
export function iso(v: unknown): string | null {
  if (v == null) return null;
  if (typeof v === "string") {
    const d = new Date(v);
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
  }
  if (v instanceof Date) return v.toISOString();
  const t = v as { toDate?: () => Date; _seconds?: number; seconds?: number };
  if (typeof t.toDate === "function") return t.toDate().toISOString();
  const secs = t._seconds ?? t.seconds;
  if (typeof secs === "number") return new Date(secs * 1000).toISOString();
  return null;
}

const str = (v: unknown): string | null => (typeof v === "string" && v.trim() !== "" ? v.trim() : null);
const num = (v: unknown): number | null => (typeof v === "number" && Number.isFinite(v) ? v : null);

function toUser(doc: QueryDocumentSnapshot<DocumentData>): AppUser {
  const d = doc.data();
  return {
    uid: doc.id,
    name: (d.name as string) ?? "",
    phone: (d.phone as string) ?? "",
    role: (d.role as AppUser["role"]) ?? "parent",
    lang: d.lang,
    district: str(d.district) ?? undefined,
    village: str(d.village) ?? undefined,
    email: str(d.email) ?? undefined,
    ashaId: str(d.ashaId) ?? undefined,
    phc: str(d.phc) ?? undefined,
    disabled: Boolean(d.disabled),
    createdAt: iso(d.createdAt) ?? undefined,
    deletionRequestedAt: iso(d.deletionRequestedAt) ?? undefined,
  };
}

export interface Records {
  users: Map<string, AppUser>;
  ashas: AppUser[];
  children: ChildRow[];
  screenings: ScreeningRow[];
  referrals: ReferralRow[];
  followups: FollowupRow[];
}

/** Loads and joins everything the dashboard needs in one pass. */
export async function loadRecords(options: { withTrials?: boolean } = {}): Promise<Records> {
  const [usersSnap, childrenSnap, screeningsSnap, referralsSnap, followupsSnap] = await Promise.all([
    db.collection("users").get(),
    db.collection("children").get(),
    db.collection("screenings").get(),
    db.collection("referrals").get(),
    db.collection("followups").get(),
  ]);

  const users = new Map<string, AppUser>();
  usersSnap.docs.forEach((doc) => users.set(doc.id, toUser(doc)));
  const ashas = [...users.values()].filter((u) => u.role === "asha");
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());

  // Follow-ups first (children need their next visit).
  const rawFollowups = followupsSnap.docs.map((doc) => ({ id: doc.id, d: doc.data() }));
  const nextVisit = new Map<string, string>();
  for (const { d } of rawFollowups) {
    const visit = iso(d.visitDate);
    if (d.completed || !visit || typeof d.childId !== "string") continue;
    const cur = nextVisit.get(d.childId);
    if (!cur || visit < cur) nextVisit.set(d.childId, visit);
  }

  const children: ChildRow[] = childrenSnap.docs.map((doc) => {
    const d = doc.data();
    const risk = (d.risk ?? {}) as { nicu?: boolean; nicuDuration?: number };
    const last = d.lastScreening as { date?: unknown; type?: string; result?: string } | undefined;
    const creator = users.get(d.createdBy);
    // The ASHA worker assigned on the dashboard; else the one who registered the baby.
    const assignedUid = str(d.assignedAsha);
    const assigned = assignedUid ? users.get(assignedUid) : undefined;
    const carer = assignedUid ? assigned : creator?.role === "asha" ? creator : undefined;
    const lastResult = last ? normalizeResult(last.result) : "new";
    const base = {
      nicu: Boolean(risk.nicu),
      nicuDays: num(risk.nicuDuration),
      gestationalAge: num(d.gestationalAge),
      birthWeight: num(d.birthWeight),
    };
    return {
      childId: doc.id,
      childCode: str(d.childCode),
      rchId: str(d.rchId),
      name: str(d.name) ?? "Unnamed baby",
      dob: iso(d.dob),
      gender: normalizeGender(d.gender),
      parentName: (d.parentName as string) ?? "",
      parentPhone: (d.parentPhone as string) ?? "",
      village: str(d.village),
      district: carer?.district ?? null,
      createdBy: (d.createdBy as string) ?? "",
      registeredByName: creator?.name || null,
      registeredByRole: creator?.role ?? null,
      assignedAsha: assignedUid
        ? {
            uid: assignedUid,
            // Name copied onto the baby when assigned, if the profile is gone.
            name: assigned?.name || str(d.assignedAshaName) || "ASHA worker",
            ashaId: assigned?.ashaId ?? null,
            disabled: Boolean(assigned?.disabled) || !assigned,
          }
        : null,
      ashaUid: assignedUid ?? (creator?.role === "asha" ? creator.uid : null),
      ashaName: carer?.name || (assignedUid ? str(d.assignedAshaName) : null),
      ...base,
      birthType: str(d.birthType),
      hospitalName: str(d.hospitalName),
      risks: riskFlags(base),
      // The last screening is the source of truth; older records kept only
      // `status`, which may hold BOA enum names.
      status: last ? lastResult : normalizeResult(d.status),
      lastScreening: last
        ? { date: iso(last.date), type: last.type === "boa" ? "boa" : "q", result: lastResult }
        : null,
      nextVisit: nextVisit.get(doc.id) ?? null,
      latestReferral: null, // filled in below, once referrals are loaded
      createdAt: iso(d.createdAt),
    } satisfies ChildRow;
  });
  const childById = new Map(children.map((c) => [c.childId, c]));

  const screenings: ScreeningRow[] = screeningsSnap.docs.map((doc) => {
    const d = doc.data();
    const child = childById.get(d.childId);
    const by = users.get(d.conductedBy);
    const b = d.b as ScreeningRow["b"] | undefined;
    return {
      screeningId: doc.id,
      childId: (d.childId as string) ?? "",
      childName: child?.name ?? null,
      childCode: child?.childCode ?? null,
      village: child?.village ?? null,
      district: child?.district ?? null,
      conductedBy: (d.conductedBy as string) ?? "",
      conductedByName: by?.name || null,
      conductedByRole: by?.role ?? null,
      type: d.type === "boa" ? "boa" : "q",
      result: normalizeResult(d.result),
      date: iso(d.date),
      offline: Boolean(d.offline),
      videoUrl: str(d.videoUrl),
      pdfUrl: str(d.pdfUrl),
      q: d.q,
      // Motion traces are only needed on the child record page.
      b: b ? (options.withTrials ? b : { ...b, trials: b.trials?.map(withoutTrace) }) : undefined,
    };
  });
  screenings.sort((a, b) => (b.date ?? "").localeCompare(a.date ?? ""));

  const referrals: ReferralRow[] = referralsSnap.docs.map((doc) => {
    const d = doc.data();
    const child = childById.get(d.childId);
    const date = iso(d.date);
    const outcome = d.outcome as string | undefined;
    return {
      referralId: doc.id,
      childId: (d.childId as string) ?? "",
      childName: child?.name ?? null,
      childCode: child?.childCode ?? null,
      village: child?.village ?? null,
      district: child?.district ?? null,
      parentPhone: child?.parentPhone ?? null,
      ashaId: (d.ashaId as string) ?? "",
      ashaName: users.get(d.ashaId)?.name || null,
      screeningId: (d.screeningId as string) ?? "",
      reason: (d.reason as string) ?? "",
      hospital: (d.hospital as string) ?? "",
      status: (["pending", "scheduled", "visited", "tested", "resolved"].includes(d.status)
        ? d.status
        : "pending") as ReferralStatus,
      outcome: (outcome === "normal" || outcome === "hearing_loss" || outcome === "repeat"
        ? outcome
        : null) as ReferralOutcome | null,
      date,
      notes: str(d.notes),
      updatedAt: iso(d.updatedAt),
      daysOpen: date ? Math.max(0, Math.floor((today.getTime() - new Date(date).getTime()) / DAY)) : 0,
    };
  });
  referrals.sort((a, b) => (b.date ?? "").localeCompare(a.date ?? ""));
  // Newest referral per child (the list is sorted newest first).
  for (const r of referrals) {
    const child = childById.get(r.childId);
    if (child && !child.latestReferral) child.latestReferral = { status: r.status, outcome: r.outcome, date: r.date };
  }

  const followups: FollowupRow[] = rawFollowups.map(({ id, d }) => {
    const child = childById.get(d.childId);
    const visit = iso(d.visitDate);
    const visitDay = visit ? new Date(visit) : null;
    const overdue = !d.completed && visitDay != null && visitDay < today;
    const ownerUid = (d.ashaId as string) ?? "";
    const owner = users.get(ownerUid);
    const workerUid = visitWorkerFor({ uid: ownerUid, isAsha: owner?.role === "asha" }, child?.ashaUid ?? null);
    return {
      followupId: id,
      childId: (d.childId as string) ?? "",
      childName: child?.name ?? null,
      childCode: child?.childCode ?? null,
      village: child?.village ?? null,
      district: child?.district ?? null,
      ashaId: ownerUid,
      ashaName: owner?.name || null,
      workerUid,
      workerName: workerUid ? users.get(workerUid)?.name || child?.ashaName || null : null,
      visitDate: visit,
      completed: Boolean(d.completed),
      completedAt: iso(d.completedAt),
      completedBy: str(d.completedBy),
      notes: str(d.notes),
      purpose: str(d.purpose),
      outcome: str(d.outcome),
      isOverdue: overdue,
      daysOverdue: overdue && visitDay ? Math.floor((today.getTime() - visitDay.getTime()) / DAY) : 0,
    };
  });
  followups.sort((a, b) => (a.visitDate ?? "").localeCompare(b.visitDate ?? ""));

  return { users, ashas, children, screenings, referrals, followups };
}

/** Standard JSON error response for API routes. */
export function serverError(where: string, err: unknown) {
  console.error(`[${where}]`, err);
  return Response.json({ error: "Something went wrong while loading data. Please try again." }, { status: 500 });
}
