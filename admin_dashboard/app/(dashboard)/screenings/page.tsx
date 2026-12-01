"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { Download, Play, Stethoscope } from "lucide-react";
import {
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  FilterChips,
  inputClass,
  PageHeader,
  Pagination,
  RefreshButton,
  ResultBadge,
  ResultLegend,
  SearchInput,
  Select,
  SkeletonRows,
  Table,
} from "@/components/ui";
import VideoModal, { type VideoTarget } from "@/components/video-modal";
import { ReportButton, useReportViewer } from "@/components/report-viewer";
import { TEST_HELP, TEST_NAME } from "@/lib/labels";
import { reportNumber } from "@/lib/report";
import { useApi } from "@/lib/use-api";
import { cn, downloadCsv, formatDate, formatDateTime, todayStamp } from "@/lib/utils";
import type { ResultLevel, ScreeningRow } from "@/lib/types";

const PAGE = 25;
type Period = "all" | "7d" | "30d" | "month" | "lastMonth" | "custom";

/** [from, to) in milliseconds for a period, or nulls for "no limit". */
function periodRange(p: Period, from: string, to: string): [number | null, number | null] {
  const now = new Date();
  const day = 24 * 60 * 60 * 1000;
  const startToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  switch (p) {
    case "7d":
      return [startToday - 6 * day, null];
    case "30d":
      return [startToday - 29 * day, null];
    case "month":
      return [new Date(now.getFullYear(), now.getMonth(), 1).getTime(), null];
    case "lastMonth":
      return [new Date(now.getFullYear(), now.getMonth() - 1, 1).getTime(), new Date(now.getFullYear(), now.getMonth(), 1).getTime()];
    case "custom":
      return [
        from ? new Date(`${from}T00:00:00`).getTime() : null,
        to ? new Date(`${to}T00:00:00`).getTime() + day : null,
      ];
    default:
      return [null, null];
  }
}

const roleLabel = (role: string | null) => (role === "asha" ? "ASHA worker" : role === "parent" ? "Parent" : role ?? "");

export default function ScreeningReportsPage() {
  const { data, error, loading, reload } = useApi<{ screenings: ScreeningRow[] }>("/api/screenings");
  const { openReport, viewer } = useReportViewer();
  const [video, setVideo] = useState<VideoTarget | null>(null);
  const [search, setSearch] = useState("");
  const [type, setType] = useState<"all" | "q" | "boa">("all");
  const [result, setResult] = useState<"all" | ResultLevel>("all");
  const [period, setPeriod] = useState<Period>("all");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const [videoOnly, setVideoOnly] = useState(false);
  const [page, setPage] = useState(0);

  const all = useMemo(() => data?.screenings ?? [], [data]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    const [fromT, toT] = periodRange(period, from, to);
    return all.filter((s) => {
      if (type !== "all" && s.type !== type) return false;
      if (result !== "all" && s.result !== result) return false;
      if (videoOnly && !s.videoUrl) return false;
      const t = s.date ? new Date(s.date).getTime() : null;
      if (fromT != null && (t == null || t < fromT)) return false;
      if (toT != null && (t == null || t >= toT)) return false;
      if (!q) return true;
      return [s.childName, s.childCode, s.conductedByName, s.village, s.district, reportNumber(s.type, s.screeningId)]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q));
    });
  }, [all, search, type, result, period, from, to, videoOnly]);

  const reset = <T,>(set: (v: T) => void) => (v: T) => {
    set(v);
    setPage(0);
  };
  const rows = filtered.slice(page * PAGE, (page + 1) * PAGE);
  const withReport = all.filter((s) => s.pdfUrl).length;

  const exportCsv = () =>
    downloadCsv(
      `Baalshravya_screenings_${todayStamp()}.csv`,
      ["Date", "Report no.", "Baby", "Child ID", "Village", "District", "Test", "Result", "Risk score %", "AI agreement %",
        "Done by", "Role", "PDF report", "Session video"],
      filtered.map((s) => [
        formatDateTime(s.date),
        reportNumber(s.type, s.screeningId),
        s.childName,
        s.childCode,
        s.village,
        s.district,
        TEST_NAME[s.type],
        s.result === "new" ? "" : s.result,
        s.q?.pct != null ? Math.round(s.q.pct) : "",
        s.b?.aiAgree != null ? Math.round(s.b.aiAgree * 100) : "",
        s.conductedByName,
        roleLabel(s.conductedByRole),
        s.pdfUrl ? "Yes" : "Not uploaded yet",
        s.videoUrl ? "Yes" : "No",
      ]),
    );

  return (
    <>
      {viewer}
      {video && <VideoModal target={video} onClose={() => setVideo(null)} />}

      <PageHeader
        title="Screening reports"
        subtitle={
          data
            ? `${filtered.length.toLocaleString("en-IN")} of ${all.length.toLocaleString("en-IN")} screenings · ${withReport.toLocaleString("en-IN")} with a PDF report`
            : "Every questionnaire and BOA hearing test, with the PDF report exactly as made in the app"
        }
        actions={
          <>
            <RefreshButton onClick={reload} loading={loading} />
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
        <div className="space-y-3">
          <SearchInput
            value={search}
            onChange={reset(setSearch)}
            placeholder="Search by baby, child ID, report number, examiner or village"
          />
          <div className="flex flex-wrap items-center gap-3">
            <FilterChips
              value={type}
              onChange={reset(setType)}
              options={[
                { value: "all", label: "All tests" },
                { value: "q", label: TEST_NAME.q },
                { value: "boa", label: TEST_NAME.boa },
              ]}
            />
            <FilterChips<"all" | ResultLevel>
              value={result}
              onChange={reset(setResult)}
              options={[
                { value: "all", label: "Any result" },
                { value: "refer", label: "Refer" },
                { value: "monitor", label: "Monitor" },
                { value: "pass", label: "Pass" },
              ]}
            />
          </div>
          <div className="flex flex-wrap items-end gap-3">
            <label className="text-sm">
              <span className="mb-1 block font-medium text-slate-700">Period</span>
              <Select
                label="Period"
                value={period}
                onChange={(v) => reset(setPeriod)(v as Period)}
                options={[
                  { value: "all", label: "All time" },
                  { value: "7d", label: "Last 7 days" },
                  { value: "30d", label: "Last 30 days" },
                  { value: "month", label: "This month" },
                  { value: "lastMonth", label: "Last month" },
                  { value: "custom", label: "Choose dates…" },
                ]}
              />
            </label>
            {period === "custom" && (
              <>
                <label className="text-sm">
                  <span className="mb-1 block font-medium text-slate-700">From</span>
                  <input type="date" value={from} onChange={(e) => reset(setFrom)(e.target.value)} className={cn(inputClass, "w-44")} />
                </label>
                <label className="text-sm">
                  <span className="mb-1 block font-medium text-slate-700">To</span>
                  <input type="date" value={to} onChange={(e) => reset(setTo)(e.target.value)} className={cn(inputClass, "w-44")} />
                </label>
              </>
            )}
            <label className="flex h-10 items-center gap-2 text-sm font-medium text-slate-700">
              <input
                type="checkbox"
                checked={videoOnly}
                onChange={(e) => reset(setVideoOnly)(e.target.checked)}
                className="h-4 w-4 rounded border-slate-300 accent-brand-600"
              />
              Only with session video
            </label>
          </div>
        </div>
      </Card>

      <ResultLegend className="mb-4" />

      <Card padded={false}>
        {/* Phones: one card per screening, with the report button visible */}
        <div className="md:hidden">
          {loading && !data ? (
            <div className="divide-y divide-line">
              {Array.from({ length: 5 }).map((_, i) => (
                <div key={i} className="space-y-2 px-4 py-4">
                  <div className="h-4 w-1/2 animate-pulse rounded bg-slate-100" />
                  <div className="h-3 w-3/4 animate-pulse rounded bg-slate-100" />
                </div>
              ))}
            </div>
          ) : filtered.length === 0 ? (
            <EmptyState
              icon={Stethoscope}
              title={all.length === 0 ? "No screenings yet" : "No screenings match"}
              message={all.length === 0 ? "Screenings done in the mobile app appear here." : "Try another search or period."}
            />
          ) : (
            <ul className="divide-y divide-line">
              {rows.map((s) => (
                <li key={s.screeningId} className="px-4 py-3.5">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <Link href={`/children/${s.childId}`} className="font-semibold text-brand-700 hover:underline">
                        {s.childName ?? "Unknown baby"}
                      </Link>
                      <p className="text-xs text-slate-500">
                        {TEST_NAME[s.type]} · {formatDate(s.date)}
                      </p>
                      <p className="font-mono text-xs text-slate-500">{reportNumber(s.type, s.screeningId)}</p>
                    </div>
                    <ResultBadge result={s.result} />
                  </div>
                  <div className="mt-2 flex flex-wrap items-center gap-2">
                    <ReportButton s={s} onOpen={openReport} small />
                    {s.videoUrl && (
                      <Button
                        icon={Play}
                        className="h-8 px-3 text-xs"
                        onClick={() =>
                          setVideo({ url: s.videoUrl!, trials: s.b?.trials, title: `${s.childName ?? "BOA test"} · ${formatDate(s.date)}` })
                        }
                      >
                        Video
                      </Button>
                    )}
                  </div>
                </li>
              ))}
            </ul>
          )}
        </div>

        <div className="hidden md:block">
          <Table head={["Date", "Baby", "Test", "Result", "Done by", "PDF report"]}>
            {loading && !data ? (
              <SkeletonRows rows={8} cols={6} />
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={6}>
                  <EmptyState
                    icon={Stethoscope}
                    title={all.length === 0 ? "No screenings yet" : "No screenings match"}
                    message={all.length === 0 ? "Screenings done in the mobile app appear here." : "Try another search or period."}
                  />
                </td>
              </tr>
            ) : (
              rows.map((s) => (
                <tr key={s.screeningId} className="border-b border-line align-top last:border-0">
                  <td className="whitespace-nowrap px-4 py-3 text-slate-700">
                    {formatDate(s.date)}
                    <p className="font-mono text-xs text-slate-500">{reportNumber(s.type, s.screeningId)}</p>
                  </td>
                  <td className="px-4 py-3">
                    <Link href={`/children/${s.childId}`} className="font-semibold text-brand-700 hover:underline">
                      {s.childName ?? "Unknown baby"}
                    </Link>
                    <p className="text-xs text-slate-500">{[s.childCode, s.village].filter(Boolean).join(" · ") || "—"}</p>
                  </td>
                  <td className="px-4 py-3 text-slate-800" title={TEST_HELP[s.type]}>
                    {TEST_NAME[s.type]}
                  </td>
                  <td className="px-4 py-3">
                    <ResultBadge result={s.result} />
                  </td>
                  <td className="px-4 py-3 text-slate-700">
                    {s.conductedByName ?? "—"}
                    <p className="text-xs text-slate-500">{roleLabel(s.conductedByRole)}</p>
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex flex-wrap items-center gap-2">
                      <ReportButton s={s} onOpen={openReport} small />
                      {s.videoUrl && (
                        <Button
                          icon={Play}
                          className="h-8 px-3 text-xs"
                          onClick={() =>
                            setVideo({ url: s.videoUrl!, trials: s.b?.trials, title: `${s.childName ?? "BOA test"} · ${formatDate(s.date)}` })
                          }
                        >
                          Video
                        </Button>
                      )}
                    </div>
                  </td>
                </tr>
              ))
            )}
          </Table>
        </div>
        <Pagination page={page} pageSize={PAGE} total={filtered.length} onPage={setPage} />
      </Card>
    </>
  );
}
