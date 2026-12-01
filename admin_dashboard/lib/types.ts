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
  /** District of the ASHA worker who registered the child (if any). */
  district: string | null;
  createdBy: string;
  registeredByName: string | null;
  registeredByRole: string | null;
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
  ashaId: string;
  ashaName: string | null;
  visitDate: string | null;
  completed: boolean;
  completedAt: string | null;
  notes: string | null;
  purpose: string | null;
  outcome: string | null;
  isOverdue: boolean;
  daysOverdue: number;
}

export interface AshaPerformance extends AppUser {
  childrenRegistered: number;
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
