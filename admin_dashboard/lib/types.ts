// Shared types between the API routes and the dashboard pages.
// All dates are ISO strings (or null) — Firestore Timestamps are converted
// on the server so every page renders them the same way.

export type ResultLevel = "pass" | "monitor" | "refer" | "new";
export type Gender = "M" | "F" | "O" | "";
export type RiskFlag = "nicu" | "nicu5" | "preterm" | "lbw" | "vlbw";

export interface AppUser {
  uid: string;
  name: string;
  phone: string;
  role: "asha" | "parent" | "clinician" | "admin";
  lang?: string;
  district?: string;
  village?: string;
  email?: string;
  /** Government ASHA identifier (ASHA workers only). */
  ashaId?: string;
  /** Primary health centre / sub-centre. */
  phc?: string;
  /** Firebase Auth account disabled by an administrator. */
  disabled?: boolean;
  createdAt?: string;
  /** Parent asked in the app for the account and records to be deleted. */
  deletionRequestedAt?: string;
}

/** A parent account on the Account deletion page. */
export interface ParentAccountRow {
  uid: string;
  name: string;
  phone: string;
  email: string | null;
  createdAt: string | null;
  deletionRequestedAt: string | null;
  babies: number;
  screenings: number;
}

export type AuditAction =
  | "asha.create"
  | "asha.pinReset"
  | "asha.disable"
  | "asha.enable"
  | "asha.edit"
  | "asha.delete"
  | "asha.remind"
  | "staff.add"
  | "staff.remove"
  | "account.delete"
  | "child.assignAsha"
  | "app.config"
  | "report.open";

/** A read-only dashboard account (doctor, district official), on the Dashboard users page. */
export interface DashboardUser {
  uid: string;
  email: string;
  name: string;
  /** Job and workplace, e.g. "ENT surgeon, District Hospital". */
  title: string | null;
  /** Sees only this district's babies; null = all districts. */
  district: string | null;
  addedAt: string | null;
  addedBy: string | null;
  /** Last sign-in (any Firebase sign-in, normally the dashboard). */
  lastSignIn: string | null;
}

/** The last WhatsApp reminder about overdue visits opened for a worker. */
export interface LastReminder {
  at: string | null;
  /** E-mail of the admin who opened it. */
  by: string | null;
  visits: number;
}

/** One line of the Activity log. */
export interface AuditEntry {
  id: string;
  at: string | null;
  actorEmail: string | null;
  action: AuditAction;
  targetLabel: string | null;
  details: Record<string, string | number | boolean | null> | null;
}

/** What happened to one baby in POST /api/children/assign. */
export interface AssignResult {
  childId: string;
  status: "assigned" | "removed" | "unchanged" | "error";
  error?: string;
  visitsMoved?: number;
  referralsMoved?: number;
}

/** A registered infant, normalised and joined with the registering user. */
export interface ChildRow {
  childId: string;
  childCode: string | null;
  rchId: string | null;
  name: string;
  dob: string | null;
  gender: Gender;
  parentName: string;
  parentPhone: string;
  village: string | null;
  /** District of the ASHA worker who looks after the child (if any). */
  district: string | null;
  createdBy: string;
  registeredByName: string | null;
  registeredByRole: string | null;
  /** The ASHA worker assigned to the baby on this dashboard (usually for a baby its family registered). */
  assignedAsha: { uid: string; name: string; ashaId: string | null; disabled: boolean } | null;
  /** Who looks after the baby: the assigned ASHA worker, else the ASHA worker who registered it. */
  ashaUid: string | null;
  ashaName: string | null;
  birthWeight: number | null;
  gestationalAge: number | null;
  birthType: string | null;
  nicu: boolean;
  nicuDays: number | null;
  hospitalName: string | null;
  risks: RiskFlag[];
  /** Current result: last screening result, or "new" when never screened. */
  status: ResultLevel;
  lastScreening: { date: string | null; type: "q" | "boa"; result: ResultLevel } | null;
  /** Next open follow-up visit, if any. */
  nextVisit: string | null;
  /** The most recent hospital referral, if any. */
  latestReferral: { status: ReferralStatus; outcome: ReferralOutcome | null; date: string | null } | null;
  createdAt: string | null;
}

export interface BoaTrial {
  db: number;
  hz: number;
  /** Observer judgement: y = response, n = no response, u = uncertain */
  r: string;
  /** Silent check (catch) trial */
  c: boolean;
  /** AI confidence 0–1 */
  ai: number;
  /** AI response type: startle | bodyMovement | stilling | eyeOpening | none */
  det: string;
  /** Response latency (ms) */
  ms: number;
  /** AI verdict: y / n / u (inconclusive) — motion-v1 and later */
  aiv?: string;
  /** Peak motion z-score */
  z?: number;
  /** Fraction of frames rejected (camera shake / lighting) */
  af?: number;
  /** Stimulus onset position inside the session video (ms) */
  vt?: number;
  /** Estimated ambient noise at onset (dB SPL) */
  nz?: number;
  /** Motion z-score trace, 200 ms bins from −3 s (to the end of the detection window) */
  tr?: number[];
  /** Sound: t = 1 kHz warble tone, v = voice "ba ba ba". Missing on older records (= tone). */
  st?: string;
  /** Who decided `r`: o = the person watching, a = automatically from the camera. Missing = person. */
  by?: string;
}

export interface ScreeningRow {
  screeningId: string;
  childId: string;
  childName: string | null;
  childCode: string | null;
  village: string | null;
  district: string | null;
  conductedBy: string;
  conductedByName: string | null;
  conductedByRole: string | null;
  type: "q" | "boa";
  result: ResultLevel;
  date: string | null;
  offline: boolean;
  videoUrl: string | null;
  pdfUrl: string | null;
  q?: {
    answers?: Record<string, string>;
    score?: number;
    pct?: number;
    age?: number;
  };
  b?: {
    outcome?: string;
    noise?: number;
    trials?: BoaTrial[];
    videoMs?: number;
    aiAgree?: number;
    aiModel?: string;
    rel?: number;
    consent?: boolean;
  };
}

export type ReferralStatus = "pending" | "scheduled" | "visited" | "tested" | "resolved";
export type ReferralOutcome = "normal" | "hearing_loss" | "repeat";

export interface ReferralRow {
  referralId: string;
  childId: string;
  childName: string | null;
  childCode: string | null;
  village: string | null;
  district: string | null;
  parentPhone: string | null;
  ashaId: string;
  ashaName: string | null;
  screeningId: string;
  reason: string;
  hospital: string;
  status: ReferralStatus;
  outcome: ReferralOutcome | null;
  date: string | null;
  notes: string | null;
  updatedAt: string | null;
  /** Days since the referral was made. */
  daysOpen: number;
}

export interface FollowupRow {
  followupId: string;
  childId: string;
  childName: string | null;
  childCode: string | null;
  village: string | null;
  district: string | null;
  /** Who owns the visit (the ASHA worker, or a parent for the family's own screening). */
  ashaId: string;
  ashaName: string | null;
  /**
   * The ASHA worker who should do the visit: the owner if an ASHA worker,
   * otherwise the worker assigned to the baby; null when the family has none.
   */
  workerUid: string | null;
  workerName: string | null;
  visitDate: string | null;
  completed: boolean;
  completedAt: string | null;
  /** Who marked the visit done (null on older records). */
  completedBy: string | null;
  notes: string | null;
  purpose: string | null;
  outcome: string | null;
  isOverdue: boolean;
  daysOverdue: number;
}

export interface AshaPerformance extends AppUser {
  childrenRegistered: number;
  /** Babies registered by their families and assigned to this worker. */
  babiesAssigned: number;
  childrenScreened: number;
  screeningsDone: number;
  referralsMade: number;
  pendingReferrals: number;
  followupsDone: number;
  overdueVisits: number;
  lastActivity?: string | null;
}

// ── Programme analytics ──────────────────────────────────────────────────────

export type EhdiState = "done" | "due" | "overdue" | "waiting" | "notNeeded";

export interface EhdiStep {
  targetMonths: 1 | 3 | 6;
  deadline: string;
  state: EhdiState;
}

export type AlertKind =
  | "visitOverdue"
  | "referralStale"
  | "notScreened"
  | "diagnosisOverdue"
  | "interventionOverdue";

export interface AttentionItem {
  kind: AlertKind;
  severity: "high" | "medium";
  childId: string;
  childName: string;
  childCode: string | null;
  village: string | null;
  ashaName: string | null;
  days: number;
  date: string | null;
}

export interface ProgrammeIndicators {
  registered: number;
  screenedChildren: number;
  screenings: number;
  questionnaires: number;
  boaTests: number;
  pass: number;
  monitor: number;
  refer: number;
  firstScreenings: number;
  firstScreenedBy1Month: number;
  referralsMade: number;
  diagnosesRecorded: number;
  hearingLossConfirmed: number;
  visitsCompleted: number;
  visitsNotPossible: number;
}

export interface OverviewData {
  totals: {
    children: number;
    screened: number;
    notScreened: number;
    screenedBy1Month: number;
    eligibleFor1Month: number;
    statusCounts: Record<ResultLevel, number>;
    /** Babies whose latest result is Refer and who already have a hospital test result. */
    referTested: number;
    pendingReferrals: number;
    staleReferrals: number;
    diagnosisOverdue: number;
    hearingLossConfirmed: number;
    overdueVisits: number;
    ashas: number;
    activeAshas30d: number;
    screeningsThisMonth: number;
    /** Parents who asked in the app for their account to be deleted. */
    deletionRequests: number;
  };
  attention: AttentionItem[];
  /** The most recent screenings (without answers and trial data). */
  latest: ScreeningRow[];
  generatedAt: string;
}

export interface ReportData {
  period: { from: string; to: string; label: string };
  indicators: ProgrammeIndicators;
  byDistrict: (ProgrammeIndicators & { district: string })[];
  byAsha: (ProgrammeIndicators & { uid: string; name: string; ashaId: string | null; district: string | null })[];
  referrals: ReferralRow[];
  generatedAt: string;
}
