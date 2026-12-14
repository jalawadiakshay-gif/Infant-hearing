"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { CalendarCheck, Download, MessageCircle } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  FilterChips,
  PageHeader,
  Pagination,
  RefreshButton,
  SearchInput,
  SkeletonRows,
  Table,
} from "@/components/ui";
import { VisitRemindersDialog } from "@/components/visit-reminders";
import { useIsAdmin } from "@/components/auth-provider";
import { PURPOSE_LABELS, VISIT_OUTCOME_LABELS } from "@/lib/analytics";
import { useApi } from "@/lib/use-api";
import { downloadCsv, formatDate, todayStamp } from "@/lib/utils";
import type { FollowupRow } from "@/lib/types";

const PAGE = 25;
type View = "overdue" | "upcoming" | "completed" | "all";

export default function HomeVisitsPage() {
  const { data, error, loading, reload } = useApi<{ followups: FollowupRow[] }>("/api/followups");
  const [view, setView] = useState<View>("overdue");
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(0);
  const [reminding, setReminding] = useState(false);
  const isAdmin = useIsAdmin(); // reminders are sent by administrators

  const all = useMemo(() => data?.followups ?? [], [data]);
  const counts = useMemo(
    () => ({
      overdue: all.filter((f) => f.isOverdue).length,
      upcoming: all.filter((f) => !f.completed && !f.isOverdue).length,
      completed: all.filter((f) => f.completed).length,
    }),
    [all],
  );

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    const base =
      view === "overdue"
        ? all.filter((f) => f.isOverdue).sort((a, b) => b.daysOverdue - a.daysOverdue)
        : view === "upcoming"
          ? all.filter((f) => !f.completed && !f.isOverdue)
          : view === "completed"
            ? all.filter((f) => f.completed).sort((a, b) => (b.completedAt ?? "").localeCompare(a.completedAt ?? ""))
            : all;
    if (!q) return base;
    return base.filter((f) =>
      [f.childName, f.childCode, f.workerName, f.village, f.district].filter(Boolean).some((v) => String(v).toLowerCase().includes(q)),
    );
  }, [all, view, search]);
  const rows = filtered.slice(page * PAGE, (page + 1) * PAGE);
  const reset = <T,>(set: (v: T) => void) => (v: T) => {
    set(v);
    setPage(0);
  };

  const exportCsv = () =>
    downloadCsv(
      `Baalshravya_home_visits_${todayStamp()}.csv`,
      ["Visit date", "Baby", "Child ID", "Village", "District", "Reason", "Status", "Days overdue", "Done on", "ASHA worker", "Notes"],
      filtered.map((f) => [
        formatDate(f.visitDate),
        f.childName,
        f.childCode,
        f.village,
        f.district,
        PURPOSE_LABELS[f.purpose ?? ""] ?? "Home visit",
        f.completed ? VISIT_OUTCOME_LABELS[f.outcome ?? "done"] ?? "Visit done" : f.isOverdue ? "Overdue" : "Planned",
        f.isOverdue ? f.daysOverdue : "",
        formatDate(f.completedAt),
        f.workerName,
        f.notes,
      ]),
    );

  return (
    <>
      <PageHeader
        title="Home visits"
        subtitle="Visits by ASHA workers. They are planned automatically after a Monitor or Refer result."
        actions={
          <>
            <RefreshButton onClick={reload} loading={loading} />
            {isAdmin && (
              <Button icon={MessageCircle} onClick={() => setReminding(true)} disabled={!data || counts.overdue === 0}>
                Remind on WhatsApp
              </Button>
            )}
            <Button icon={Download} onClick={exportCsv} disabled={!data || filtered.length === 0}>
              Download list (CSV)
            </Button>
          </>
        }
      />

      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}

      <Card className="mb-4">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
          <FilterChips<View>
            value={view}
            onChange={reset(setView)}
            options={[
              { value: "overdue", label: "Overdue", count: counts.overdue },
              { value: "upcoming", label: "Planned", count: counts.upcoming },
              { value: "completed", label: "Done", count: counts.completed },
              { value: "all", label: "All", count: all.length },
            ]}
          />
          <SearchInput value={search} onChange={reset(setSearch)} placeholder="Search by baby, ASHA worker or village" className="flex-1" />
        </div>
      </Card>

      <Card padded={false}>
        <Table head={["Visit date", "Baby", "Reason", "Status", "ASHA worker", "Notes"]}>
          {loading && !data ? (
            <SkeletonRows rows={6} cols={6} />
          ) : filtered.length === 0 ? (
            <tr>
              <td colSpan={6}>
                <EmptyState
                  icon={CalendarCheck}
                  title={view === "overdue" ? "No overdue visits" : "No visits in this list"}
                  message={view === "overdue" ? "Every planned visit is on time." : undefined}
                />
              </td>
            </tr>
          ) : (
            rows.map((f) => (
              <tr key={f.followupId} className="border-b border-line align-top last:border-0">
                <td className="whitespace-nowrap px-4 py-3 text-slate-800">{formatDate(f.visitDate)}</td>
                <td className="px-4 py-3">
                  <Link href={`/children/${f.childId}`} className="font-semibold text-brand-700 hover:underline">
                    {f.childName ?? "Unknown baby"}
                  </Link>
                  <p className="text-xs text-slate-500">{[f.childCode, f.village].filter(Boolean).join(" · ") || "—"}</p>
                </td>
                <td className="px-4 py-3 text-slate-700">{PURPOSE_LABELS[f.purpose ?? ""] ?? "Home visit"}</td>
                <td className="whitespace-nowrap px-4 py-3">
                  {f.completed ? (
                    <>
                      <Badge tone={f.outcome === "refused" || f.outcome === "moved" ? "monitor" : "pass"}>
                        {VISIT_OUTCOME_LABELS[f.outcome ?? "done"] ?? "Visit done"}
                      </Badge>
                      <p className="mt-0.5 text-xs text-slate-500">{formatDate(f.completedAt)}</p>
                    </>
                  ) : f.isOverdue ? (
                    <Badge tone="refer">
                      Overdue {f.daysOverdue} day{f.daysOverdue === 1 ? "" : "s"}
                    </Badge>
                  ) : (
                    <Badge tone="brand">Planned</Badge>
                  )}
                </td>
                <td className="px-4 py-3 text-slate-700">
                  {f.workerName ?? <span className="text-slate-400">No ASHA worker</span>}
                </td>
                <td className="max-w-sm whitespace-pre-line px-4 py-3 text-slate-600">{f.notes ?? "—"}</td>
              </tr>
            ))
          )}
        </Table>
        <Pagination page={page} pageSize={PAGE} total={filtered.length} onPage={setPage} />
      </Card>

      {reminding && <VisitRemindersDialog followups={all} onClose={() => setReminding(false)} />}
    </>
  );
}
