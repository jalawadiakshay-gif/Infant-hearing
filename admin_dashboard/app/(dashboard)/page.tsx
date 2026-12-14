"use client";

import Link from "next/link";
import { useState, useSyncExternalStore } from "react";
import { useRouter } from "next/navigation";
import { Baby, CalendarClock, CheckCircle2, ChevronRight, ClipboardList, Clock, Hospital, Search, UserX, X } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  Notice,
  PageHeader,
  RefreshButton,
  ResultBadge,
  SearchInput,
  StatCard,
} from "@/components/ui";
import { ReportButton, useReportViewer } from "@/components/report-viewer";
import { alertText, plural, TEST_NAME } from "@/lib/labels";
import { useApi } from "@/lib/use-api";
import { formatDate, formatDateTime } from "@/lib/utils";
import type { OverviewData } from "@/lib/types";

function greeting(now = new Date()) {
  const h = now.getHours();
  return h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening";
}

export default function HomePage() {
  const router = useRouter();
  const { data, error, loading, reload } = useApi<OverviewData>("/api/stats");
  const { openReport, viewer } = useReportViewer();
  const [query, setQuery] = useState("");
  const [showAllTasks, setShowAllTasks] = useState(false);
  const t = data?.totals;
  const tasks = data?.attention ?? [];
  const shownTasks = showAllTasks ? tasks : tasks.slice(0, 8);
  const waiting = loading && !data;

  const find = (e: React.FormEvent) => {
    e.preventDefault();
    const q = query.trim();
    router.push(q ? `/children?q=${encodeURIComponent(q)}` : "/children");
  };

  return (
    <>
      {viewer}
      <PageHeader
        title={greeting()}
        subtitle={
          data
            ? `Infant hearing screening programme · updated ${formatDateTime(data.generatedAt)}`
            : "Infant hearing screening programme"
        }
        actions={<RefreshButton onClick={reload} loading={loading} />}
      />

      {error && (
        <div className="mb-6">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}

      {t && t.deletionRequests > 0 && (
        <div className="mb-6">
          <Notice tone="refer" icon={UserX}>
            {plural(t.deletionRequests, "parent has", "parents have")} asked for their account and records to be deleted.{" "}
            <Link href="/account-deletion" className="font-semibold underline">
              Review the requests
            </Link>
          </Notice>
        </div>
      )}

      {/* Find a baby */}
      <form onSubmit={find} className="mb-6 rounded-xl border border-line bg-white p-4 shadow-sm" role="search">
        <label htmlFor="find-baby" className="mb-2 block text-sm font-semibold text-ink">
          Find a baby
        </label>
        <div className="flex flex-col gap-2 sm:flex-row">
          <SearchInput
            id="find-baby"
            value={query}
            onChange={setQuery}
            placeholder="Baby or parent name, child ID, phone number or RCH number"
            className="flex-1"
          />
          <Button type="submit" variant="primary" icon={Search}>
            Search
          </Button>
        </div>
      </form>

      <HowItWorks />

      {/* Headline numbers — each opens the matching list */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <StatCard
          icon={Baby}
          label="Babies registered"
          value={t ? t.children.toLocaleString("en-IN") : "—"}
          hint={t ? `${t.screened.toLocaleString("en-IN")} screened at least once` : undefined}
          href="/children"
          loading={waiting}
        />
        <StatCard
          icon={Clock}
          tone={t && t.notScreened > 0 ? "monitor" : "neutral"}
          label="Not screened yet"
          value={t ? t.notScreened.toLocaleString("en-IN") : "—"}
          hint="Registered, no screening done"
          href="/children?status=new"
          loading={waiting}
        />
        <StatCard
          icon={Hospital}
          tone="refer"
          label="Refer: hospital test needed"
          value={t ? t.statusCounts.refer.toLocaleString("en-IN") : "—"}
          hint={t ? `${t.referTested} of them already have a hospital result` : undefined}
          href="/children?status=refer"
          loading={waiting}
        />
        <StatCard
          icon={CalendarClock}
          tone={t && t.overdueVisits > 0 ? "refer" : "neutral"}
          label="Home visits overdue"
          value={t ? t.overdueVisits.toLocaleString("en-IN") : "—"}
          hint="The visit date has passed"
          href="/followups"
          loading={waiting}
        />
      </div>

      <div className="mt-6 grid grid-cols-1 gap-6 xl:grid-cols-5">
        {/* To do */}
        <Card className="xl:col-span-3" title="To do" subtitle="Babies who need action now, most urgent first" padded={false}>
          {waiting ? (
            <ListSkeleton rows={5} />
          ) : tasks.length === 0 ? (
            <EmptyState
              icon={CheckCircle2}
              title="Nothing urgent"
              message="No overdue home visits, waiting hospital referrals or missed screening goals."
            />
          ) : (
            <ul className="divide-y divide-line">
              {shownTasks.map((a, i) => {
                const text = alertText(a);
                return (
                  <li key={`${a.childId}-${a.kind}-${i}`}>
                    <Link href={`/children/${a.childId}`} className="flex items-start gap-3 px-5 py-3.5 hover:bg-slate-50">
                      <div className="min-w-0 flex-1">
                        <p className="font-semibold text-ink">
                          {a.childName}
                          {a.village && <span className="font-normal text-slate-500"> · {a.village}</span>}
                        </p>
                        <p className="text-sm text-slate-800">{text.problem}</p>
                        <p className="text-xs text-slate-500">
                          {text.action}
                          {a.ashaName ? ` ASHA worker: ${a.ashaName}.` : ""}
                        </p>
                      </div>
                      <Badge tone={a.severity === "high" ? "refer" : "monitor"}>{a.severity === "high" ? "Urgent" : "Soon"}</Badge>
                      <ChevronRight className="mt-0.5 h-5 w-5 shrink-0 text-slate-400" aria-hidden />
                    </Link>
                  </li>
                );
              })}
            </ul>
          )}
          {tasks.length > 8 && (
            <div className="flex items-center justify-between gap-3 border-t border-line px-5 py-3 text-sm text-slate-600">
              <span>
                {showAllTasks ? `Showing all ${tasks.length}` : `Showing 8 of ${tasks.length}`}
                {tasks.length >= 50 ? " (the 50 most urgent)" : ""}
              </span>
              <Button variant="ghost" onClick={() => setShowAllTasks((v) => !v)}>
                {showAllTasks ? "Show fewer" : "Show all"}
              </Button>
            </div>
          )}
        </Card>

        {/* Latest reports */}
        <Card
          className="xl:col-span-2"
          title="Latest screening reports"
          subtitle="The PDF report exactly as made in the app"
          padded={false}
          actions={
            <Link href="/screenings" className="text-sm font-semibold text-brand-700 hover:underline">
              See all
            </Link>
          }
        >
          {waiting ? (
            <ListSkeleton rows={4} />
          ) : !data || data.latest.length === 0 ? (
            <EmptyState icon={ClipboardList} title="No screenings yet" message="Screenings done in the mobile app appear here." />
          ) : (
            <ul className="divide-y divide-line">
              {data.latest.map((s) => (
                <li key={s.screeningId} className="flex flex-wrap items-center gap-x-3 gap-y-2 px-5 py-3">
                  <div className="min-w-[10rem] flex-1">
                    <Link href={`/children/${s.childId}`} className="font-semibold text-brand-700 hover:underline">
                      {s.childName ?? "Unknown baby"}
                    </Link>
                    <p className="text-xs text-slate-500">
                      {TEST_NAME[s.type]} · {formatDate(s.date)}
                    </p>
                  </div>
                  <ResultBadge result={s.result} />
                  <ReportButton s={s} onOpen={openReport} small />
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </>
  );
}

function ListSkeleton({ rows }: { rows: number }) {
  return (
    <div className="divide-y divide-line">
      {Array.from({ length: rows }).map((_, i) => (
        <div key={i} className="space-y-2 px-5 py-4">
          <div className="h-4 w-1/3 animate-pulse rounded bg-slate-100" />
          <div className="h-3 w-2/3 animate-pulse rounded bg-slate-100" />
        </div>
      ))}
    </div>
  );
}

// ── "How this works" — shown until the user hides it (remembered on this browser) ──

const HOWTO_KEY = "bs-howto-hidden";
const howtoListeners = new Set<() => void>();

function subscribeHowto(cb: () => void) {
  howtoListeners.add(cb);
  window.addEventListener("storage", cb);
  return () => {
    howtoListeners.delete(cb);
    window.removeEventListener("storage", cb);
  };
}

function howtoHidden(): boolean {
  try {
    return window.localStorage.getItem(HOWTO_KEY) === "1";
  } catch {
    return false;
  }
}

function HowItWorks() {
  // Hidden on the server render; shown after hydration unless dismissed.
  const hidden = useSyncExternalStore(subscribeHowto, howtoHidden, () => true);
  if (hidden) return null;

  const hide = () => {
    try {
      window.localStorage.setItem(HOWTO_KEY, "1");
    } catch {
      /* storage blocked: hide for this visit only */
    }
    howtoListeners.forEach((cb) => cb());
  };

  const steps = [
    <>ASHA workers and parents screen babies in the <b>mobile app</b> (questionnaire and BOA hearing test).</>,
    <>Each result and its <b>PDF report</b> arrive here once the phone is online.</>,
    <>Open <b>Babies</b> to find a baby, read their reports and see what to do next.</>,
    <>Use <b>Hospital referrals</b> and <b>Home visits</b> to follow up until every baby is cared for.</>,
  ];

  return (
    <section className="relative mb-6 rounded-xl border border-brand-200 bg-brand-50 p-4 sm:p-5" aria-labelledby="howto-title">
      <button
        type="button"
        onClick={hide}
        className="absolute right-3 top-3 rounded-lg p-1.5 text-brand-700 hover:bg-brand-100"
        aria-label="Hide this guide"
      >
        <X className="h-4 w-4" />
      </button>
      <h2 id="howto-title" className="mb-3 pr-8 text-sm font-semibold text-brand-800">
        How this dashboard works
      </h2>
      <ol className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {steps.map((step, i) => (
          <li key={i} className="flex gap-3 text-sm text-slate-700">
            <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-brand-600 text-xs font-bold text-white">
              {i + 1}
            </span>
            <span>{step}</span>
          </li>
        ))}
      </ol>
    </section>
  );
}
