"use client";

import { useMemo, useState } from "react";
import { useParams } from "next/navigation";
import {
  AlertTriangle,
  Check,
  CheckCheck,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  CircleDashed,
  ClipboardList,
  Copy,
  FileText,
  Hourglass,
  MinusCircle,
  Pencil,
  Play,
  Printer,
  UserCheck,
  XCircle,
} from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  InfoItem,
  Notice,
  OutcomeBadge,
  PageHeader,
  RefreshButton,
  ResultBadge,
  Table,
} from "@/components/ui";
import VideoModal, { aiLabel, answerLabel, disagrees, fmtMs, soundLabel, type VideoTarget } from "@/components/video-modal";
import { ReportButton, reportTarget, useReportViewer, type ReportTarget } from "@/components/report-viewer";
import ReferralDialog from "@/components/referral-dialog";
import { useIsAdmin } from "@/components/auth-provider";
import { AssignAshaDialog } from "@/components/assign-asha";
import { PURPOSE_LABELS, REFERRAL_STATUS_LABELS, RISK_LABELS, VISIT_OUTCOME_LABELS } from "@/lib/analytics";
import { nextStep, RESULT_HELP, TEST_HELP, TEST_NAME } from "@/lib/labels";
import { QUESTIONS, SECTION_TITLES } from "@/lib/question-bank";
import { reportNumber } from "@/lib/report";
import { useApi } from "@/lib/use-api";
import { ageLabel, cn, formatDate, formatDateTime, genderLabel } from "@/lib/utils";
import type { ChildRow, EhdiStep, FollowupRow, ReferralRow, ReferralStatus, ResultLevel, ScreeningRow } from "@/lib/types";

interface ChildRecord {
  child: ChildRow;
  screenings: ScreeningRow[];
  referrals: ReferralRow[];
  followups: FollowupRow[];
  ehdi: EhdiStep[];
}

const roleLabel = (role: string | null) =>
  role === "asha" ? "ASHA worker" : role === "parent" ? "parent" : role ? role : null;

export default function BabyRecordPage() {
  const { id } = useParams<{ id: string }>();
  const { data, error, loading, reload } = useApi<ChildRecord>(id ? `/api/children/${id}` : null);
  const { openReport, viewer } = useReportViewer();
  const [video, setVideo] = useState<VideoTarget | null>(null);
  const [editing, setEditing] = useState<ReferralRow | null>(null);
  const [assigning, setAssigning] = useState(false);
  const [saved, setSaved] = useState<string | null>(null);
  // Read-only viewers get no buttons that change records (the server refuses them too).
  const isAdmin = useIsAdmin();

  if (loading && !data) {
    return (
      <>
        <PageHeader title="Baby record" back={{ href: "/children", label: "All babies" }} />
        <div className="space-y-4">
          {Array.from({ length: 4 }).map((_, i) => (
            <div key={i} className="h-32 animate-pulse rounded-xl border border-line bg-white" />
          ))}
        </div>
      </>
    );
  }

  if (!data) {
    return (
      <>
        <PageHeader title="Baby record" back={{ href: "/children", label: "All babies" }} />
        <ErrorNotice message={error ?? "This baby could not be found."} onRetry={reload} />
      </>
    );
  }

  const { child, screenings, referrals, followups, ehdi } = data;
  const latestReport = screenings.find((s) => s.pdfUrl) ?? null;

  return (
    <>
      {viewer}
      {video && <VideoModal target={video} onClose={() => setVideo(null)} />}
      {assigning && (
        <AssignAshaDialog
          child={child}
          onClose={() => setAssigning(false)}
          onSaved={(message) => {
            setAssigning(false);
            setSaved(message);
            reload();
          }}
        />
      )}
      {editing && (
        <ReferralDialog
          referral={editing}
          onClose={() => setEditing(null)}
          onSaved={() => {
            setEditing(null);
            reload();
          }}
        />
      )}

      <PageHeader
        title={child.name}
        back={{ href: "/children", label: "All babies" }}
        subtitle={`${child.childCode ?? "No child ID"} · ${ageLabel(child.dob)} old · ${genderLabel(child.gender)}`}
        actions={
          <>
            <RefreshButton onClick={reload} loading={loading} />
            <Button icon={Printer} onClick={() => window.print()}>
              Print page
            </Button>
          </>
        }
      />

      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}
      {saved && (
        <div className="no-print mb-4">
          <Notice tone="pass" icon={CheckCircle2}>
            {saved}
          </Notice>
        </div>
      )}

      <Summary
        child={child}
        latestReport={latestReport}
        onOpenReport={openReport}
        onAssign={isAdmin ? () => setAssigning(true) : undefined}
      />

      <div className="mt-6 grid grid-cols-1 gap-6 xl:grid-cols-3">
        <div className="min-w-0 space-y-6 xl:col-span-2">
          <ScreeningsSection screenings={screenings} onReport={openReport} onVideo={setVideo} />
          <ReferralSection referrals={referrals} onEdit={isAdmin ? setEditing : undefined} />
          <VisitsSection followups={followups} />
        </div>
        <div className="min-w-0 space-y-6">
          <TimelineCard steps={ehdi} />
          <DetailsCard child={child} />
        </div>
      </div>
    </>
  );
}

// ── Summary ──────────────────────────────────────────────────────────────────

const STATUS_PANEL: Record<ResultLevel, string> = {
  refer: "border-rose-200 bg-rose-50",
  monitor: "border-amber-200 bg-amber-50",
  pass: "border-emerald-200 bg-emerald-50",
  new: "border-slate-200 bg-slate-50",
};

function Summary({
  child,
  latestReport,
  onOpenReport,
  onAssign,
}: {
  child: ChildRow;
  latestReport: ScreeningRow | null;
  onOpenReport: (t: ReportTarget) => void;
  /** Absent for read-only viewers. */
  onAssign?: () => void;
}) {
  const step = nextStep(child);
  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-5">
      <Card className="lg:col-span-3" title="Baby and family">
        <dl className="grid grid-cols-1 gap-x-6 gap-y-4 sm:grid-cols-2">
          <InfoItem label="Parent / guardian">{child.parentName || "—"}</InfoItem>
          <InfoItem label="Phone">
            {child.parentPhone ? (
              <a href={`tel:${child.parentPhone}`} className="text-brand-700 hover:underline">
                {child.parentPhone}
              </a>
            ) : (
              "—"
            )}
          </InfoItem>
          <InfoItem label="Village / district">{[child.village, child.district].filter(Boolean).join(", ") || "—"}</InfoItem>
          <InfoItem label="Date of birth">{formatDate(child.dob)}</InfoItem>
          <InfoItem label="Registered by">
            {child.registeredByName ?? "—"}
            {roleLabel(child.registeredByRole) && (
              <span className="ml-1 text-xs text-slate-500">({roleLabel(child.registeredByRole)})</span>
            )}
          </InfoItem>
          <InfoItem label="Risk factors at birth">
            {child.risks.length === 0 ? "None recorded" : child.risks.map((r) => RISK_LABELS[r]).join(", ")}
          </InfoItem>
          <div className="sm:col-span-2">
            <InfoItem label="ASHA worker">
              <AshaWorker child={child} onAssign={onAssign} />
            </InfoItem>
          </div>
        </dl>
      </Card>

      <section className={cn("rounded-xl border p-5 shadow-sm lg:col-span-2", STATUS_PANEL[child.status])}>
        <p className="text-xs font-semibold uppercase tracking-wide text-slate-600">Current result</p>
        <div className="mt-2 flex flex-wrap items-center gap-2">
          <ResultBadge result={child.status} className="px-2.5 py-1 text-sm" />
          {child.lastScreening && (
            <span className="text-sm text-slate-600">
              {TEST_NAME[child.lastScreening.type]} · {formatDate(child.lastScreening.date)}
            </span>
          )}
        </div>
        <p className="mt-3 text-sm text-slate-800">
          {RESULT_HELP[child.status].meaning} {RESULT_HELP[child.status].next}
        </p>
        <p className={cn("mt-3 text-sm", step.urgent ? "font-semibold text-rose-800" : "font-medium text-ink")}>
          Next step: {step.text}
        </p>
        {latestReport && (
          <Button
            variant="primary"
            icon={FileText}
            className="no-print mt-4 w-full sm:w-auto"
            onClick={() => onOpenReport(reportTarget(latestReport))}
          >
            Open latest report
          </Button>
        )}
      </section>
    </div>
  );
}

/** Who looks after the baby, and (administrators) the button to choose or change the worker. */
function AshaWorker({ child, onAssign }: { child: ChildRow; onAssign?: () => void }) {
  const a = child.assignedAsha;
  const byAsha = child.registeredByRole === "asha";
  return (
    <span className="flex flex-wrap items-center gap-x-3 gap-y-1">
      {a ? (
        <span>
          {a.name}
          {a.ashaId && <span className="ml-1 font-mono text-xs text-slate-500">{a.ashaId}</span>}
          {a.disabled ? (
            <span className="ml-1 text-xs font-semibold text-rose-700">(account disabled — choose another worker)</span>
          ) : (
            <span className="ml-1 text-xs text-slate-500">(assigned)</span>
          )}
        </span>
      ) : byAsha ? (
        <span>
          {child.registeredByName ?? "—"} <span className="text-xs text-slate-500">(registered the baby)</span>
        </span>
      ) : (
        <span className="text-amber-800">None yet — the family registered this baby</span>
      )}
      {onAssign && (
        <Button variant="ghost" icon={UserCheck} className="no-print -my-1 h-8 px-2 text-sm" onClick={onAssign}>
          {a || byAsha ? "Change" : "Choose a worker"}
        </Button>
      )}
    </span>
  );
}

// ── Screening reports ────────────────────────────────────────────────────────

function ScreeningsSection({
  screenings,
  onReport,
  onVideo,
}: {
  screenings: ScreeningRow[];
  onReport: (t: ReportTarget) => void;
  onVideo: (v: VideoTarget) => void;
}) {
  return (
    <Card
      title={`Screening reports (${screenings.length})`}
      subtitle="Newest first. Each screening has the PDF report made by the app."
      padded={screenings.length === 0}
    >
      {screenings.length === 0 ? (
        <EmptyState icon={ClipboardList} title="No screenings yet" message="Screenings done in the mobile app appear here." />
      ) : (
        <ul className="divide-y divide-line">
          {screenings.map((s) => (
            <ScreeningItem key={s.screeningId} s={s} onReport={onReport} onVideo={onVideo} />
          ))}
        </ul>
      )}
    </Card>
  );
}

function ScreeningItem({
  s,
  onReport,
  onVideo,
}: {
  s: ScreeningRow;
  onReport: (t: ReportTarget) => void;
  onVideo: (v: VideoTarget) => void;
}) {
  const [open, setOpen] = useState(false);
  const isBoa = s.type === "boa";
  const title = `${TEST_NAME[s.type]} · ${formatDate(s.date)}`;
  const by = roleLabel(s.conductedByRole);

  return (
    <li className="px-5 py-4">
      <div className="flex flex-wrap items-start gap-x-4 gap-y-3">
        <div className="min-w-[14rem] flex-1">
          <div className="flex flex-wrap items-center gap-2">
            <p className="font-semibold text-ink" title={TEST_HELP[s.type]}>
              {TEST_NAME[s.type]}
            </p>
            <ResultBadge result={s.result} />
          </div>
          <p className="mt-0.5 text-sm text-slate-600">
            {formatDateTime(s.date)}
            {s.conductedByName ? ` · by ${s.conductedByName}${by ? ` (${by})` : ""}` : ""}
          </p>
          <p className="font-mono text-xs text-slate-500">Report {reportNumber(s.type, s.screeningId)}</p>
        </div>
        <div className="no-print flex flex-wrap items-center gap-2">
          <ReportButton s={s} onOpen={onReport} primary />
          {s.videoUrl && (
            <Button icon={Play} onClick={() => onVideo({ url: s.videoUrl!, trials: s.b?.trials, title })}>
              Session video
            </Button>
          )}
          <Button
            variant="ghost"
            icon={open ? ChevronUp : ChevronDown}
            onClick={() => setOpen((o) => !o)}
            aria-expanded={open}
          >
            {open ? "Hide details" : "Details"}
          </Button>
        </div>
      </div>
      {open && (
        <div className="mt-4 rounded-lg border border-line p-4">
          {isBoa ? <BoaDetails s={s} onVideo={onVideo} title={title} /> : <QuestionnaireDetails s={s} />}
        </div>
      )}
    </li>
  );
}

function BoaDetails({ s, onVideo, title }: { s: ScreeningRow; onVideo: (v: VideoTarget) => void; title: string }) {
  const trials = s.b?.trials ?? [];
  const flagged = trials.filter(disagrees).length;
  return (
    <div className="space-y-4">
      <dl className="grid grid-cols-2 gap-4 sm:grid-cols-4">
        <InfoItem label="Room noise">{s.b?.noise != null ? `${s.b.noise.toFixed(0)} dB (approx.)` : "—"}</InfoItem>
        <InfoItem label="AI agreed with person's answers">{s.b?.aiAgree != null ? `${Math.round(s.b.aiAgree * 100)}%` : "—"}</InfoItem>
        <InfoItem label="Test reliability">{s.b?.rel != null ? `${Math.round(s.b.rel * 100)}%` : "—"}</InfoItem>
        <InfoItem label="Video length">{s.b?.videoMs ? fmtMs(s.b.videoMs) : "—"}</InfoItem>
      </dl>
      {!s.videoUrl && (
        <p className="text-sm text-slate-500">
          {s.b?.consent === false
            ? "No session video: the family did not agree to recording."
            : "The session video has not been uploaded (yet)."}
        </p>
      )}
      {flagged > 0 && (
        <Notice tone="monitor">
          In {flagged} trial{flagged > 1 ? "s" : ""}{" "}
          the person watching changed the AI&apos;s answer. Review those moments in the video.
        </Notice>
      )}
      {trials.length === 0 ? (
        <p className="text-sm text-slate-500">No trial data recorded for this session.</p>
      ) : (
        <div className="overflow-hidden rounded-lg border border-line">
          <Table head={["#", "Sound", "Answer", "AI (camera)", "Reaction time", "Video"]}>
            {trials.map((t, i) => (
              <tr key={i} className={cn("border-b border-line last:border-0", disagrees(t) && "bg-amber-50")}>
                <td className="px-4 py-2.5 text-slate-500">{i + 1}</td>
                <td className="px-4 py-2.5 font-medium">{soundLabel(t)}</td>
                <td
                  className={cn(
                    "px-4 py-2.5 font-semibold",
                    t.r === "y" ? "text-emerald-700" : t.r === "n" ? "text-rose-700" : "text-amber-700",
                  )}
                >
                  {answerLabel(t)}
                </td>
                <td className="px-4 py-2.5 text-slate-700">
                  {aiLabel(t)}
                  {t.aiv && t.aiv !== "u" && <span className="ml-1 text-xs text-slate-500">{Math.round((t.ai ?? 0) * 100)}%</span>}
                </td>
                <td className="px-4 py-2.5 text-slate-700">{t.ms ? `${t.ms} ms` : "—"}</td>
                <td className="px-4 py-2.5">
                  {t.vt != null && s.videoUrl ? (
                    <button
                      type="button"
                      onClick={() => onVideo({ url: s.videoUrl!, trials, startMs: t.vt, title })}
                      className="inline-flex items-center gap-1 font-mono text-brand-700 hover:underline"
                    >
                      <Play className="h-3 w-3" aria-hidden /> {fmtMs(t.vt)}
                    </button>
                  ) : (
                    <span className="text-slate-400">—</span>
                  )}
                </td>
              </tr>
            ))}
          </Table>
        </div>
      )}
      <p className="text-xs text-slate-500">The AI column is advice only. The trained observer&apos;s judgement decides each result.</p>
    </div>
  );
}

type Answer = "yes" | "partial" | "no" | "unanswered";

function parseAnswer(raw: string): Answer {
  const v = raw.split(".").pop()?.toLowerCase() ?? "";
  if (v === "yes" || v === "y") return "yes";
  if (v === "no" || v === "n") return "no";
  if (v === "partial" || v === "sometimes") return "partial";
  return "unanswered";
}

function concernOf(id: string, a: Answer): number {
  const q = QUESTIONS[id];
  if (!q || !q.scored || a === "unanswered") return 0;
  const score = a === "yes" ? 1 : a === "partial" ? 0.5 : 0;
  return q.reverseScored ? 1 - score : score;
}

function QuestionnaireDetails({ s }: { s: ScreeningRow }) {
  const [showAll, setShowAll] = useState(false);
  const answers = useMemo(() => {
    return Object.entries(s.q?.answers ?? {})
      .map(([id, raw]) => {
        const a = parseAnswer(raw);
        return { id, answer: a, concern: concernOf(id, a), q: QUESTIONS[id] };
      })
      .sort((x, y) => x.id.localeCompare(y.id, undefined, { numeric: true }));
  }, [s.q?.answers]);
  const concerns = answers.filter((a) => a.concern > 0);
  const shown = showAll ? answers : concerns;
  const label = (a: Answer) => (a === "yes" ? "Yes" : a === "no" ? "No" : a === "partial" ? "Sometimes" : "Not answered");

  return (
    <div className="space-y-4">
      <dl className="grid grid-cols-2 gap-4 sm:grid-cols-4">
        <InfoItem label="Risk score">{s.q?.pct != null ? `${s.q.pct.toFixed(0)}%` : "—"}</InfoItem>
        <InfoItem label="Age at screening">{s.q?.age != null ? `${s.q.age} months` : "—"}</InfoItem>
        <InfoItem label="Questions answered">{answers.length}</InfoItem>
        <InfoItem label="Answers of concern">{concerns.length}</InfoItem>
      </dl>
      <p className="text-xs text-slate-500">How the score is read: up to 30% Pass, 31–60% Monitor, above 60% Refer.</p>

      {answers.length === 0 ? (
        <p className="text-sm text-slate-500">No answers were stored for this questionnaire.</p>
      ) : (
        <>
          <div className="flex flex-wrap items-center justify-between gap-2">
            <p className="text-sm font-semibold text-ink">{showAll ? "All answers" : "Answers that raised a concern"}</p>
            <Button variant="ghost" onClick={() => setShowAll((v) => !v)} className="no-print">
              {showAll ? "Show concerns only" : `Show all ${answers.length} answers`}
            </Button>
          </div>
          {shown.length === 0 ? (
            <Notice tone="pass" icon={CheckCircle2}>
              No answer raised a concern.
            </Notice>
          ) : (
            <ul className="divide-y divide-line rounded-lg border border-line">
              {shown.map((a) => (
                <li key={a.id} className={cn("flex items-start justify-between gap-4 px-4 py-3", a.concern > 0 && "bg-amber-50/60")}>
                  <div className="min-w-0">
                    <p className="text-sm text-ink">{a.q?.text ?? a.id}</p>
                    <p className="text-xs text-slate-500">{a.q ? SECTION_TITLES[a.q.section] : "Question not in the current questionnaire"}</p>
                  </div>
                  <Badge tone={a.concern >= 1 ? "refer" : a.concern > 0 ? "monitor" : "neutral"}>{label(a.answer)}</Badge>
                </li>
              ))}
            </ul>
          )}
        </>
      )}
    </div>
  );
}

// ── Hospital referral ────────────────────────────────────────────────────────

const STEPS: ReferralStatus[] = ["pending", "scheduled", "visited", "tested", "resolved"];
const STEP_SHORT: Record<ReferralStatus, string> = {
  pending: "Referred",
  scheduled: "Appointment",
  visited: "Visited",
  tested: "Tested",
  resolved: "Closed",
};

function ReferralSection({ referrals, onEdit }: { referrals: ReferralRow[]; onEdit?: (r: ReferralRow) => void }) {
  return (
    <Card title="Hospital referral" subtitle="Hospital hearing test (OAE / ABR). Goal: tested by 3 months of age.">
      {referrals.length === 0 ? (
        <p className="text-sm text-slate-600">
          No hospital referral. A referral is made automatically when a BOA hearing test result is Refer.
        </p>
      ) : (
        <div className="divide-y divide-line">
          {referrals.map((r) => {
            const current = STEPS.indexOf(r.status);
            const waitingLong = r.status === "pending" && r.daysOpen >= 14;
            return (
              <div key={r.referralId} className="space-y-3 py-4 first:pt-0 last:pb-0">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <p className="font-semibold text-ink">{REFERRAL_STATUS_LABELS[r.status]}</p>
                    <p className={cn("text-sm", waitingLong ? "font-semibold text-rose-700" : "text-slate-600")}>
                      Referred on {formatDate(r.date)} ({r.daysOpen} day{r.daysOpen === 1 ? "" : "s"} ago)
                      {r.ashaName ? ` by ${r.ashaName}` : ""}
                    </p>
                  </div>
                  {onEdit && (
                    <Button icon={Pencil} onClick={() => onEdit(r)} className="no-print">
                      Update
                    </Button>
                  )}
                </div>
                <ol className="flex flex-wrap items-center gap-y-2" aria-label="Referral progress">
                  {STEPS.map((st, i) => {
                    const done = i <= current;
                    return (
                      <li key={st} className="flex items-center">
                        <span
                          className={cn(
                            "flex h-6 w-6 items-center justify-center rounded-full text-xs font-bold",
                            done ? "bg-care-600 text-white" : "bg-slate-200 text-slate-500",
                          )}
                          aria-hidden
                        >
                          {done ? <Check className="h-3.5 w-3.5" /> : i + 1}
                        </span>
                        <span className={cn("ml-1.5 text-xs", done ? "font-semibold text-ink" : "text-slate-500")}>
                          {STEP_SHORT[st]}
                          <span className="sr-only">{done ? " (done)" : " (not yet)"}</span>
                        </span>
                        {i < STEPS.length - 1 && <span className="mx-2 h-px w-5 bg-slate-300" aria-hidden />}
                      </li>
                    );
                  })}
                </ol>
                <dl className="grid grid-cols-1 gap-x-6 gap-y-3 sm:grid-cols-2">
                  <InfoItem label="Hospital">{r.hospital || "Not chosen yet"}</InfoItem>
                  <InfoItem label="Hospital test result">
                    <OutcomeBadge outcome={r.outcome} />
                  </InfoItem>
                  {(r.notes || r.reason) && (
                    <div className="sm:col-span-2">
                      <InfoItem label="Notes">
                        <span className="whitespace-pre-line font-normal text-slate-700">{r.notes ?? r.reason}</span>
                      </InfoItem>
                    </div>
                  )}
                </dl>
              </div>
            );
          })}
        </div>
      )}
    </Card>
  );
}

// ── Home visits ──────────────────────────────────────────────────────────────

function VisitStatus({ f }: { f: FollowupRow }) {
  if (f.completed) {
    const tone = f.outcome === "refused" || f.outcome === "moved" ? "monitor" : "pass";
    return (
      <span>
        <Badge tone={tone}>{VISIT_OUTCOME_LABELS[f.outcome ?? "done"] ?? "Visit done"}</Badge>
        <span className="mt-0.5 block text-xs text-slate-500">{formatDate(f.completedAt)}</span>
      </span>
    );
  }
  if (f.isOverdue) return <Badge tone="refer">Overdue {f.daysOverdue} day{f.daysOverdue === 1 ? "" : "s"}</Badge>;
  return <Badge tone="brand">Planned</Badge>;
}

function VisitsSection({ followups }: { followups: FollowupRow[] }) {
  return (
    <Card title={`Home visits (${followups.length})`} padded={followups.length === 0}>
      {followups.length === 0 ? (
        <p className="text-sm text-slate-600">No home visits. Visits are planned automatically after a Monitor or Refer result.</p>
      ) : (
        <Table head={["Visit date", "Reason", "Status", "ASHA worker", "Notes"]}>
          {followups.map((f) => (
            <tr key={f.followupId} className="border-b border-line align-top last:border-0">
              <td className="whitespace-nowrap px-4 py-3">{formatDate(f.visitDate)}</td>
              <td className="px-4 py-3">{PURPOSE_LABELS[f.purpose ?? ""] ?? "Home visit"}</td>
              <td className="px-4 py-3">
                <VisitStatus f={f} />
              </td>
              <td className="px-4 py-3 text-slate-700">{f.ashaName ?? "—"}</td>
              <td className="max-w-sm whitespace-pre-line px-4 py-3 text-slate-600">{f.notes ?? "—"}</td>
            </tr>
          ))}
        </Table>
      )}
    </Card>
  );
}

// ── 1-3-6 timeline ───────────────────────────────────────────────────────────

const TIMELINE_TITLES = [
  "Screening by 1 month",
  "Hospital test by 3 months (if Refer)",
  "Support by 6 months (if hearing loss)",
];

function TimelineCard({ steps }: { steps: EhdiStep[] }) {
  const meta = {
    done: { icon: CheckCircle2, cls: "text-emerald-700", label: "Done" },
    due: { icon: CircleDashed, cls: "text-brand-700", label: "Due" },
    overdue: { icon: XCircle, cls: "text-rose-700", label: "Late" },
    waiting: { icon: Hourglass, cls: "text-slate-500", label: "Waiting" },
    notNeeded: { icon: MinusCircle, cls: "text-slate-400", label: "Not needed" },
  } as const;
  return (
    <Card title="Hearing care timeline" subtitle="National 1-3-6 goals for every baby">
      {steps.length === 0 ? (
        <p className="text-sm text-slate-600">Date of birth missing, so the timeline cannot be shown.</p>
      ) : (
        <ol className="space-y-4">
          {steps.map((s, i) => {
            const m = meta[s.state];
            const Icon = m.icon;
            return (
              <li key={s.targetMonths} className="flex gap-3">
                <Icon className={cn("mt-0.5 h-5 w-5 shrink-0", m.cls)} aria-hidden />
                <div className="min-w-0 flex-1">
                  <div className="flex items-center justify-between gap-2">
                    <p className="text-sm font-semibold text-ink">{TIMELINE_TITLES[i]}</p>
                    <span className={cn("text-xs font-bold uppercase", m.cls)}>{m.label}</span>
                  </div>
                  <p className="text-xs text-slate-500">
                    {s.state === "notNeeded" ? "Not needed for this baby" : `Goal date: ${formatDate(s.deadline)}`}
                  </p>
                </div>
              </li>
            );
          })}
        </ol>
      )}
    </Card>
  );
}

// ── Birth details ────────────────────────────────────────────────────────────

function DetailsCard({ child }: { child: ChildRow }) {
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    if (!child.childCode) return;
    try {
      await navigator.clipboard.writeText(child.childCode);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      /* clipboard not available */
    }
  };

  return (
    <Card title="Birth and registration details">
      <dl className="grid grid-cols-2 gap-x-6 gap-y-4">
        <div className="col-span-2">
          <InfoItem label="Child ID">
            {child.childCode ? (
              <span className="inline-flex items-center gap-1.5 font-mono">
                {child.childCode}
                <button type="button" onClick={copy} className="no-print text-slate-400 hover:text-brand-700" aria-label="Copy child ID">
                  {copied ? <CheckCheck className="h-4 w-4 text-emerald-600" /> : <Copy className="h-4 w-4" />}
                </button>
              </span>
            ) : (
              "Not assigned"
            )}
          </InfoItem>
        </div>
        <InfoItem label="RCH / MCP number">{child.rchId ?? "—"}</InfoItem>
        <InfoItem label="Registered on">{formatDate(child.createdAt)}</InfoItem>
        <InfoItem label="Birth weight">{child.birthWeight != null ? `${child.birthWeight} kg` : "—"}</InfoItem>
        <InfoItem label="Born at">{child.gestationalAge != null ? `${child.gestationalAge} weeks` : "—"}</InfoItem>
        <InfoItem label="Delivery">{child.birthType ?? "—"}</InfoItem>
        <InfoItem label="NICU">{child.nicu ? `Yes${child.nicuDays != null ? `, ${child.nicuDays} days` : ""}` : "No"}</InfoItem>
        <div className="col-span-2">
          <InfoItem label="Birth hospital">{child.hospitalName ?? "—"}</InfoItem>
        </div>
      </dl>
      <div className="mt-4 flex flex-wrap gap-1.5 border-t border-line pt-4">
        {child.risks.length === 0 ? (
          <span className="text-sm text-slate-500">No risk factors at birth recorded.</span>
        ) : (
          child.risks.map((r) => (
            <Badge key={r} tone="monitor">
              <AlertTriangle className="h-3.5 w-3.5" aria-hidden /> {RISK_LABELS[r]}
            </Badge>
          ))
        )}
      </div>
    </Card>
  );
}
