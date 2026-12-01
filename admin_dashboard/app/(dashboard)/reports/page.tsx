"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { ChevronDown, Download, FileText } from "lucide-react";
import {
  Button,
  Card,
  ErrorNotice,
  inputClass,
  OutcomeBadge,
  PageHeader,
  ReferralStatusBadge,
  Select,
  Table,
} from "@/components/ui";
import { REFERRAL_OUTCOME_LABELS, REFERRAL_STATUS_LABELS } from "@/lib/analytics";
import { ymd } from "@/lib/report";
import { useApi } from "@/lib/use-api";
import { cn, downloadCsv, formatDate, pct } from "@/lib/utils";
import type { ProgrammeIndicators, ReportData } from "@/lib/types";

type RowKey = keyof ProgrammeIndicators | "by1";
interface Row {
  key: RowKey;
  label: string;
  sub?: boolean;
  help?: string;
}

/** The figures, grouped the way they are read in a review meeting. */
const GROUPS: { title: string; rows: Row[] }[] = [
  {
    title: "Registration and screening",
    rows: [
      { key: "registered", label: "Babies registered" },
      { key: "screenedChildren", label: "Babies screened" },
      { key: "screenings", label: "Screenings done" },
      { key: "questionnaires", label: "Questionnaires", sub: true },
      { key: "boaTests", label: "BOA hearing tests", sub: true },
    ],
  },
  {
    title: "Results of the screenings done",
    rows: [
      { key: "pass", label: "Pass" },
      { key: "monitor", label: "Monitor (re-check)" },
      { key: "refer", label: "Refer (hospital test)" },
    ],
  },
  {
    title: "Screened on time",
    rows: [
      { key: "firstScreenings", label: "Babies screened for the first time" },
      {
        key: "by1",
        label: "Of them, screened by 1 month of age",
        sub: true,
        help: "National 1-3-6 goal: every baby is screened by 1 month of age.",
      },
    ],
  },
  {
    title: "Hospital referrals",
    rows: [
      { key: "referralsMade", label: "Referrals made" },
      { key: "diagnosesRecorded", label: "Hospital test results recorded" },
      { key: "hearingLossConfirmed", label: "Hearing loss confirmed" },
    ],
  },
  {
    title: "Home visits",
    rows: [
      { key: "visitsCompleted", label: "Visits done" },
      { key: "visitsNotPossible", label: "Visits not possible (declined or moved)" },
    ],
  },
];
const ROWS = GROUPS.flatMap((g) => g.rows);

function value(ind: ProgrammeIndicators, key: RowKey): string {
  if (key === "by1") return `${ind.firstScreenedBy1Month} (${pct(ind.firstScreenedBy1Month, ind.firstScreenings)})`;
  return ind[key].toLocaleString("en-IN");
}

/** The last 12 months, newest first, plus "choose dates". */
function monthOptions(now = new Date()) {
  return Array.from({ length: 12 }, (_, i) => {
    const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
    const label = d.toLocaleDateString("en-IN", { month: "long", year: "numeric" });
    return { value: `m:${d.getFullYear()}-${d.getMonth()}`, label: i === 0 ? `${label} (this month)` : label };
  });
}

function rangeFor(choice: string, custom: { from: string; to: string }) {
  if (choice === "custom") return custom;
  const [y, m] = choice.slice(2).split("-").map(Number);
  return { from: ymd(new Date(y, m, 1)), to: ymd(new Date(y, m + 1, 0)) };
}

async function logoDataUrl(): Promise<string | null> {
  try {
    const res = await fetch("/logo-mark-128.png");
    if (!res.ok) return null;
    const blob = await res.blob();
    return await new Promise<string | null>((resolve) => {
      const reader = new FileReader();
      reader.onload = () => resolve(typeof reader.result === "string" ? reader.result : null);
      reader.onerror = () => resolve(null);
      reader.readAsDataURL(blob);
    });
  } catch {
    return null;
  }
}

export default function MonthlyReportPage() {
  const months = useMemo(() => monthOptions(), []);
  const [choice, setChoice] = useState(months[0].value);
  const [custom, setCustom] = useState(() => rangeFor(months[0].value, { from: "", to: "" }));
  const range = rangeFor(choice, custom);
  const validRange = Boolean(range.from && range.to && range.from <= range.to);
  const { data, error, loading, reload } = useApi<ReportData>(validRange ? `/api/reports?from=${range.from}&to=${range.to}` : null);
  const [exporting, setExporting] = useState(false);

  const activeAshas = useMemo(() => (data?.byAsha ?? []).filter((a) => a.screenings + a.registered + a.visitsCompleted > 0), [data]);
  const fileBase = `Baalshravya_monthly_report_${range.from}_to_${range.to}`;

  const exportCsv = () => {
    if (!data) return;
    const header = ["Figure", "Whole programme", ...data.byDistrict.map((d) => d.district)];
    const rows = ROWS.map((r) => [r.label, value(data.indicators, r.key), ...data.byDistrict.map((d) => value(d, r.key))]);
    downloadCsv(`${fileBase}.csv`, header, rows);
  };

  const exportPdf = async () => {
    if (!data) return;
    setExporting(true);
    try {
      const [{ default: jsPDF }, { default: autoTable }, logo] = await Promise.all([
        import("jspdf"),
        import("jspdf-autotable"),
        logoDataUrl(),
      ]);
      const doc = new jsPDF({ orientation: "portrait", unit: "mm", format: "a4" });
      const w = doc.internal.pageSize.getWidth();
      const blue: [number, number, number] = [11, 99, 182];
      const lastY = () => (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY;

      doc.setFillColor(...blue);
      doc.rect(0, 0, w, 26, "F");
      const textX = logo ? 32 : 14;
      if (logo) doc.addImage(logo, "PNG", 12, 5, 16, 16);
      doc.setTextColor(255, 255, 255);
      doc.setFont("helvetica", "bold");
      doc.setFontSize(15);
      doc.text("Baalshravya - Monthly report", textX, 12);
      doc.setFont("helvetica", "normal");
      doc.setFontSize(9);
      doc.text(`Infant hearing screening programme   |   Period: ${data.period.label}`, textX, 18);
      doc.text(`Generated: ${new Date(data.generatedAt).toLocaleString("en-IN")}`, textX, 22.5);

      doc.setTextColor(15, 30, 46);
      autoTable(doc, {
        startY: 32,
        head: [["Figure", "Value"]],
        body: GROUPS.flatMap((g) => [
          [
            {
              content: g.title,
              colSpan: 2,
              styles: { fontStyle: "bold" as const, fillColor: [238, 245, 252] as [number, number, number] },
            },
          ],
          ...g.rows.map((r) => [`${r.sub ? "    " : ""}${r.label}`, value(data.indicators, r.key)]),
        ]),
        theme: "grid",
        headStyles: { fillColor: blue, fontSize: 9 },
        bodyStyles: { fontSize: 9 },
        columnStyles: { 1: { halign: "right", cellWidth: 40 } },
        margin: { left: 14, right: 14 },
      });

      const section = (title: string, head: string[], body: (string | number)[][]) => {
        const y = lastY() + 8;
        doc.setFont("helvetica", "bold");
        doc.setFontSize(11);
        doc.text(title, 14, y);
        autoTable(doc, {
          startY: y + 3,
          head: [head],
          body,
          theme: "striped",
          headStyles: { fillColor: blue, fontSize: 8 },
          bodyStyles: { fontSize: 8 },
          margin: { left: 14, right: 14 },
        });
      };

      if (data.byDistrict.length > 0) {
        section(
          "By district",
          ["District", "Registered", "Screened", "Screenings", "Refer", "Screened by 1 month", "Referrals", "Hospital results"],
          data.byDistrict.map((d) => [
            d.district,
            d.registered,
            d.screenedChildren,
            d.screenings,
            d.refer,
            pct(d.firstScreenedBy1Month, d.firstScreenings),
            d.referralsMade,
            d.diagnosesRecorded,
          ]),
        );
      }
      if (activeAshas.length > 0) {
        section(
          "By ASHA worker",
          ["ASHA worker", "ASHA ID", "Registered", "Screenings", "Refer", "Referrals", "Visits done"],
          activeAshas.map((a) => [a.name, a.ashaId ?? "-", a.registered, a.screenings, a.refer, a.referralsMade, a.visitsCompleted]),
        );
      }
      if (data.referrals.length > 0) {
        section(
          "Hospital referrals made in this period",
          ["Date", "Baby", "Child ID", "Hospital", "Step", "Hospital result", "ASHA worker"],
          data.referrals.map((r) => [
            formatDate(r.date),
            r.childName ?? "-",
            r.childCode ?? "-",
            r.hospital || "Not chosen",
            REFERRAL_STATUS_LABELS[r.status],
            r.outcome ? REFERRAL_OUTCOME_LABELS[r.outcome] : "-",
            r.ashaName ?? "-",
          ]),
        );
      }

      const pages = doc.getNumberOfPages();
      for (let i = 1; i <= pages; i++) {
        doc.setPage(i);
        doc.setFont("helvetica", "normal");
        doc.setFontSize(7);
        doc.setTextColor(100, 116, 139);
        doc.text(
          `Confidential: contains child health information. Screening results are not a diagnosis.   Page ${i} of ${pages}`,
          14,
          doc.internal.pageSize.getHeight() - 8,
        );
      }
      doc.save(`${fileBase}.pdf`);
    } finally {
      setExporting(false);
    }
  };

  return (
    <>
      <PageHeader
        title="Monthly report"
        subtitle="Programme figures for a month. Download them as PDF or CSV for review meetings."
        actions={
          <>
            <Button icon={Download} onClick={exportCsv} disabled={!data || loading}>
              Download CSV
            </Button>
            <Button variant="primary" icon={FileText} onClick={exportPdf} loading={exporting} disabled={!data || loading}>
              Download PDF
            </Button>
          </>
        }
      />

      <Card className="mb-6">
        <div className="flex flex-wrap items-end gap-3">
          <label className="text-sm">
            <span className="mb-1 block font-medium text-slate-700">Month</span>
            <Select
              label="Month"
              value={choice}
              onChange={setChoice}
              className="min-w-56"
              options={[...months, { value: "custom", label: "Choose dates…" }]}
            />
          </label>
          {choice === "custom" && (
            <>
              <label className="text-sm">
                <span className="mb-1 block font-medium text-slate-700">From</span>
                <input
                  type="date"
                  value={custom.from}
                  onChange={(e) => setCustom({ ...custom, from: e.target.value })}
                  className={cn(inputClass, "w-44")}
                />
              </label>
              <label className="text-sm">
                <span className="mb-1 block font-medium text-slate-700">To</span>
                <input
                  type="date"
                  value={custom.to}
                  onChange={(e) => setCustom({ ...custom, to: e.target.value })}
                  className={cn(inputClass, "w-44")}
                />
              </label>
            </>
          )}
        </div>
        {!validRange && <p className="mt-2 text-sm text-rose-700">Choose a start date and an end date on or after it.</p>}
        {data && <p className="mt-3 text-sm text-slate-600">Showing: {data.period.label}</p>}
      </Card>

      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        {GROUPS.map((g) => (
          <Card key={g.title} title={g.title}>
            <dl className="space-y-2.5">
              {g.rows.map((r) => (
                <div key={r.key} className="flex items-baseline justify-between gap-4">
                  <dt className={cn("text-sm", r.sub ? "pl-4 text-slate-600" : "text-slate-800")} title={r.help}>
                    {r.label}
                  </dt>
                  <dd className="whitespace-nowrap text-lg font-bold tabular-nums text-ink">
                    {loading && !data ? (
                      <span className="inline-block h-5 w-10 animate-pulse rounded bg-slate-100" />
                    ) : data ? (
                      value(data.indicators, r.key)
                    ) : (
                      "—"
                    )}
                  </dd>
                </div>
              ))}
            </dl>
            {g.rows.some((r) => r.help) && (
              <p className="mt-3 text-xs text-slate-500">{g.rows.find((r) => r.help)?.help}</p>
            )}
          </Card>
        ))}
      </div>

      {data && (
        <div className="mt-6 space-y-4">
          <Breakdown title="By district" count={data.byDistrict.length} note="District of the ASHA worker who registered the baby.">
            <Table head={["District", "Registered", "Screened", "Screenings", "Refer", "Screened by 1 month", "Referrals", "Hospital results"]}>
              {data.byDistrict.map((d) => (
                <tr key={d.district} className="border-b border-line last:border-0">
                  <td className="px-4 py-3 font-semibold text-ink">{d.district}</td>
                  <td className="px-4 py-3">{d.registered}</td>
                  <td className="px-4 py-3">{d.screenedChildren}</td>
                  <td className="px-4 py-3">{d.screenings}</td>
                  <td className="px-4 py-3">{d.refer}</td>
                  <td className="px-4 py-3">{pct(d.firstScreenedBy1Month, d.firstScreenings)}</td>
                  <td className="px-4 py-3">{d.referralsMade}</td>
                  <td className="px-4 py-3">{d.diagnosesRecorded}</td>
                </tr>
              ))}
            </Table>
          </Breakdown>

          <Breakdown title="By ASHA worker" count={activeAshas.length} note="Workers with any activity in this period.">
            <Table head={["ASHA worker", "District", "Registered", "Screenings", "Refer", "Referrals", "Visits done", "Visits not possible"]}>
              {activeAshas.map((a) => (
                <tr key={a.uid} className="border-b border-line last:border-0">
                  <td className="px-4 py-3">
                    <p className="font-semibold text-ink">{a.name}</p>
                    <p className="font-mono text-xs text-slate-500">{a.ashaId ?? "—"}</p>
                  </td>
                  <td className="px-4 py-3">{a.district ?? "—"}</td>
                  <td className="px-4 py-3">{a.registered}</td>
                  <td className="px-4 py-3">{a.screenings}</td>
                  <td className="px-4 py-3">{a.refer}</td>
                  <td className="px-4 py-3">{a.referralsMade}</td>
                  <td className="px-4 py-3">{a.visitsCompleted}</td>
                  <td className="px-4 py-3">{a.visitsNotPossible}</td>
                </tr>
              ))}
            </Table>
          </Breakdown>

          <Breakdown title="Hospital referrals made in this period" count={data.referrals.length}>
            <Table head={["Date", "Baby", "Hospital", "Step", "Hospital result", "ASHA worker"]}>
              {data.referrals.map((r) => (
                <tr key={r.referralId} className="border-b border-line last:border-0">
                  <td className="whitespace-nowrap px-4 py-3">{formatDate(r.date)}</td>
                  <td className="px-4 py-3">
                    <Link href={`/children/${r.childId}`} className="font-semibold text-brand-700 hover:underline">
                      {r.childName ?? "Unknown baby"}
                    </Link>
                    <p className="font-mono text-xs text-slate-500">{r.childCode ?? "—"}</p>
                  </td>
                  <td className="px-4 py-3">{r.hospital || <span className="text-slate-400">Not chosen yet</span>}</td>
                  <td className="px-4 py-3">
                    <ReferralStatusBadge status={r.status} />
                  </td>
                  <td className="px-4 py-3">
                    <OutcomeBadge outcome={r.outcome} />
                  </td>
                  <td className="px-4 py-3">{r.ashaName ?? "—"}</td>
                </tr>
              ))}
            </Table>
          </Breakdown>
        </div>
      )}
    </>
  );
}

/** A collapsible table section; nothing to open when it is empty. */
function Breakdown({ title, count, note, children }: { title: string; count: number; note?: string; children: React.ReactNode }) {
  if (count === 0) {
    return (
      <div className="rounded-xl border border-line bg-white px-5 py-4 text-sm shadow-sm">
        <span className="font-semibold text-ink">{title}</span>
        <span className="ml-2 text-slate-500">Nothing in this period.</span>
      </div>
    );
  }
  return (
    <details className="group rounded-xl border border-line bg-white shadow-sm">
      <summary className="flex cursor-pointer list-none items-center justify-between gap-3 px-5 py-4 [&::-webkit-details-marker]:hidden">
        <span>
          <span className="font-semibold text-ink">{title}</span>
          <span className="ml-2 rounded bg-slate-100 px-1.5 text-xs text-slate-600">{count}</span>
          {note && <span className="mt-0.5 block text-xs text-slate-500">{note}</span>}
        </span>
        <ChevronDown className="h-5 w-5 shrink-0 text-slate-500 transition-transform group-open:rotate-180" aria-hidden />
      </summary>
      <div className="border-t border-line">{children}</div>
    </details>
  );
}
