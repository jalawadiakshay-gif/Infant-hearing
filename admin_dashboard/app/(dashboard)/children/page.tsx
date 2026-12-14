"use client";

import Link from "next/link";
import { Suspense, useMemo, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { AlertTriangle, Baby, CheckCircle2, ChevronRight, Download, MapPin, SlidersHorizontal, UserX, X } from "lucide-react";
import {
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  FilterChips,
  Notice,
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
import { RISK_LABELS } from "@/lib/analytics";
import { needsAsha } from "@/lib/asha-assign";
import { plural } from "@/lib/labels";
import { VillageMatchDialog } from "@/components/assign-asha";
import { useIsAdmin } from "@/components/auth-provider";
import { nextStep, TEST_NAME } from "@/lib/labels";
import { useApi } from "@/lib/use-api";
import { ageLabel, cn, downloadCsv, formatDate, genderLabel, todayStamp } from "@/lib/utils";
import type { ChildRow, ResultLevel } from "@/lib/types";

const PAGE = 25;
type StatusFilter = "all" | ResultLevel;

const RISK_FILTERS: Record<string, string> = {
  any: "All babies",
  anyRisk: "Any risk factor",
  nicu: "NICU stay",
  preterm: "Born early (preterm)",
  lbw: "Low birth weight",
};

export default function BabiesPage() {
  return (
    <Suspense>
      <Babies />
    </Suspense>
  );
}

function Babies() {
  const router = useRouter();
  const params = useSearchParams();
  const initialStatus = (["pass", "monitor", "refer", "new"].includes(params.get("status") ?? "")
    ? params.get("status")
    : "all") as StatusFilter;

  const { data, error, loading, reload } = useApi<{ children: ChildRow[] }>("/api/children");
  const [search, setSearch] = useState(params.get("q") ?? "");
  const [status, setStatus] = useState<StatusFilter>(initialStatus);
  const [risk, setRisk] = useState("any");
  const [district, setDistrict] = useState("all");
  const [asha, setAsha] = useState(params.get("asha") ?? "all");
  const [moreOpen, setMoreOpen] = useState(params.get("asha") === "none");
  const [page, setPage] = useState(0);
  const [matching, setMatching] = useState(false);
  const isAdmin = useIsAdmin(); // only administrators assign ASHA workers
  const [saved, setSaved] = useState<string | null>(null);

  const children = useMemo(() => data?.children ?? [], [data]);

  const districts = useMemo(
    () => [...new Set(children.map((c) => c.district).filter((d): d is string => !!d))].sort(),
    [children],
  );
  // The worker who looks after each baby (assigned, else the one who registered it).
  const ashas = useMemo(() => {
    const m = new Map<string, string>();
    children.forEach((c) => c.ashaUid && c.ashaName && m.set(c.ashaUid, c.ashaName));
    return [...m.entries()].sort((a, b) => a[1].localeCompare(b[1]));
  }, [children]);
  const withoutAsha = useMemo(() => children.filter(needsAsha), [children]);

  const counts = useMemo(() => {
    const c: Record<StatusFilter, number> = { all: children.length, pass: 0, monitor: 0, refer: 0, new: 0 };
    children.forEach((x) => c[x.status]++);
    return c;
  }, [children]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return children.filter((c) => {
      if (status !== "all" && c.status !== status) return false;
      if (risk === "anyRisk" && c.risks.length === 0) return false;
      if (risk === "nicu" && !c.risks.some((r) => r === "nicu" || r === "nicu5")) return false;
      if (risk === "preterm" && !c.risks.includes("preterm")) return false;
      if (risk === "lbw" && !c.risks.some((r) => r === "lbw" || r === "vlbw")) return false;
      if (district !== "all" && c.district !== district) return false;
      if (asha === "none" ? !needsAsha(c) : asha !== "all" && c.ashaUid !== asha) return false;
      if (!q) return true;
      return [c.name, c.parentName, c.parentPhone, c.village, c.childCode, c.rchId, c.registeredByName, c.ashaName]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q));
    });
  }, [children, search, status, risk, district, asha]);

  const pageRows = filtered.slice(page * PAGE, (page + 1) * PAGE);
  const resetPage = <T,>(set: (v: T) => void) => (v: T) => {
    set(v);
    setPage(0);
  };

  // Active extra filters, shown as removable chips so nothing is hidden by surprise.
  const ashaName = asha === "none" ? "none" : ashas.find(([uid]) => uid === asha)?.[1];
  const active: { label: string; clear: () => void }[] = [
    ...(risk !== "any"
      ? [{ label: RISK_FILTERS[risk] ?? risk, clear: () => resetPage(setRisk)("any") }]
      : []),
    ...(district !== "all" ? [{ label: `District: ${district}`, clear: () => resetPage(setDistrict)("all") }] : []),
    ...(asha !== "all"
      ? [{ label: asha === "none" ? "No ASHA worker" : `ASHA worker: ${ashaName ?? "selected"}`, clear: () => resetPage(setAsha)("all") }]
      : []),
  ];

  const exportCsv = () =>
    downloadCsv(
      `Baalshravya_babies_${todayStamp()}.csv`,
      ["Child ID", "RCH / MCP no.", "Name", "Date of birth", "Sex", "Parent / guardian", "Phone", "Village", "District",
        "Registered by", "ASHA worker", "Risk factors", "Latest result", "Last screening", "Last screening type", "Next step", "Next visit", "Registered on"],
      filtered.map((c) => [
        c.childCode,
        c.rchId,
        c.name,
        formatDate(c.dob),
        genderLabel(c.gender),
        c.parentName,
        c.parentPhone,
        c.village,
        c.district,
        c.registeredByName,
        c.ashaName ?? "None",
        c.risks.map((r) => RISK_LABELS[r]).join("; "),
        c.status === "new" ? "Not screened" : c.status,
        formatDate(c.lastScreening?.date),
        c.lastScreening ? TEST_NAME[c.lastScreening.type] : "",
        nextStep(c).text,
        formatDate(c.nextVisit),
        formatDate(c.createdAt),
      ]),
    );

  return (
    <>
      <PageHeader
        title="Babies"
        subtitle={
          data
            ? `${filtered.length.toLocaleString("en-IN")} of ${children.length.toLocaleString("en-IN")} babies. Click a baby to see their screening reports.`
            : "Every baby registered in the programme. Click a baby to see their screening reports."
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
      {matching && (
        <VillageMatchDialog
          babies={withoutAsha}
          onClose={() => setMatching(false)}
          onSaved={(message) => {
            setMatching(false);
            setSaved(message);
            reload();
          }}
        />
      )}
      {saved && (
        <div className="mb-4">
          <Notice tone="pass" icon={CheckCircle2}>
            {saved}
          </Notice>
        </div>
      )}
      {withoutAsha.length > 0 && (
        <div className="mb-4">
          <Notice tone="monitor" icon={UserX}>
            <p>
              <strong>{plural(withoutAsha.length, "baby", "babies")}</strong> registered by{" "}
              {withoutAsha.length === 1 ? "its family has" : "their families have"} no ASHA worker, so nobody visits
              {withoutAsha.length === 1 ? " it" : " them"} or follows up their results.
            </p>
            <div className="mt-2 flex flex-wrap gap-2">
              <Button
                icon={UserX}
                onClick={() => {
                  resetPage(setAsha)("none");
                  setMoreOpen(true);
                }}
              >
                Show {withoutAsha.length === 1 ? "it" : "them"}
              </Button>
              {isAdmin && (
                <Button variant="primary" icon={MapPin} onClick={() => setMatching(true)}>
                  Match by village
                </Button>
              )}
            </div>
          </Notice>
        </div>
      )}

      <Card className="mb-4">
        <div className="space-y-3">
          <SearchInput
            value={search}
            onChange={resetPage(setSearch)}
            placeholder="Search by baby or parent name, phone, village, child ID or RCH number"
          />
          <div className="flex flex-wrap items-center justify-between gap-3">
            <FilterChips<StatusFilter>
              value={status}
              onChange={resetPage(setStatus)}
              options={[
                { value: "all", label: "All", count: counts.all },
                { value: "refer", label: "Refer", count: counts.refer },
                { value: "monitor", label: "Monitor", count: counts.monitor },
                { value: "new", label: "Not screened", count: counts.new },
                { value: "pass", label: "Pass", count: counts.pass },
              ]}
            />
            <Button
              variant="ghost"
              icon={SlidersHorizontal}
              onClick={() => setMoreOpen((v) => !v)}
              aria-expanded={moreOpen}
            >
              {moreOpen ? "Hide filters" : "More filters"}
            </Button>
          </div>
          {moreOpen && (
            <div className="flex flex-wrap gap-2 border-t border-line pt-3">
              <Select
                label="Risk factor"
                value={risk}
                onChange={resetPage(setRisk)}
                options={Object.entries(RISK_FILTERS).map(([value, label]) => ({ value, label }))}
              />
              <Select
                label="District"
                value={district}
                onChange={resetPage(setDistrict)}
                options={[{ value: "all", label: "All districts" }, ...districts.map((d) => ({ value: d, label: d }))]}
              />
              <Select
                label="ASHA worker"
                value={asha}
                onChange={resetPage(setAsha)}
                options={[
                  { value: "all", label: "All ASHA workers" },
                  { value: "none", label: "No ASHA worker" },
                  ...ashas.map(([uid, name]) => ({ value: uid, label: name })),
                ]}
              />
            </div>
          )}
          {active.length > 0 && (
            <div className="flex flex-wrap items-center gap-2 text-sm">
              <span className="text-slate-500">Filtered by:</span>
              {active.map((f) => (
                <button
                  key={f.label}
                  type="button"
                  onClick={f.clear}
                  className="inline-flex items-center gap-1 rounded-full border border-brand-200 bg-brand-50 px-3 py-1 font-medium text-brand-800 hover:bg-brand-100"
                >
                  {f.label} <X className="h-3.5 w-3.5" aria-label="Remove filter" />
                </button>
              ))}
            </div>
          )}
        </div>
      </Card>

      <ResultLegend className="mb-4" />

      <Card padded={false}>
        {/* Phones: one card per baby, with the result and next step visible */}
        <div className="md:hidden">
          {loading && !data ? (
            <MobileSkeleton />
          ) : filtered.length === 0 ? (
            <EmptyState
              icon={Baby}
              title={children.length === 0 ? "No babies registered yet" : "No babies match"}
              message={children.length === 0 ? "Babies registered in the mobile app appear here." : "Try another search or remove a filter."}
            />
          ) : (
            <ul className="divide-y divide-line">
              {pageRows.map((c) => {
                const step = nextStep(c);
                return (
                  <li key={c.childId}>
                    <Link href={`/children/${c.childId}`} className="block px-4 py-3.5 hover:bg-brand-50/40">
                      <div className="flex items-start justify-between gap-3">
                        <div className="min-w-0">
                          <p className="font-semibold text-brand-700">{c.name}</p>
                          <p className="font-mono text-xs text-slate-500">{c.childCode ?? "No child ID"}</p>
                        </div>
                        <ResultBadge result={c.status} />
                      </div>
                      <p className="mt-1.5 text-sm text-slate-700">
                        {ageLabel(c.dob)} · {genderLabel(c.gender)}
                        {c.village ? ` · ${c.village}` : ""}
                      </p>
                      <p className="text-sm text-slate-600">
                        {c.parentName || "—"}
                        {c.parentPhone ? ` · ${c.parentPhone}` : ""}
                      </p>
                      <AshaLine c={c} />
                      {c.risks.length > 0 && (
                        <p className="mt-0.5 text-xs font-medium text-amber-800">Risk: {c.risks.map((r) => RISK_LABELS[r]).join(", ")}</p>
                      )}
                      <p className={cn("mt-1 text-sm", step.urgent ? "font-semibold text-rose-700" : "text-slate-700")}>
                        Next step: {step.text}
                      </p>
                    </Link>
                  </li>
                );
              })}
            </ul>
          )}
        </div>

        <div className="hidden md:block">
          <Table head={["Baby", "Age", "Parent", "Village", "Latest result", "Next step", ""]}>
            {loading && !data ? (
              <SkeletonRows rows={8} cols={7} />
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={7}>
                  <EmptyState
                    icon={Baby}
                    title={children.length === 0 ? "No babies registered yet" : "No babies match"}
                    message={children.length === 0 ? "Babies registered in the mobile app appear here." : "Try another search or remove a filter."}
                  />
                </td>
              </tr>
            ) : (
              pageRows.map((c) => {
                const step = nextStep(c);
                return (
                  <tr
                    key={c.childId}
                    onClick={() => router.push(`/children/${c.childId}`)}
                    className="cursor-pointer border-b border-line align-top last:border-0 hover:bg-brand-50/40"
                  >
                    <td className="px-4 py-3">
                      <Link
                        href={`/children/${c.childId}`}
                        onClick={(e) => e.stopPropagation()}
                        className="font-semibold text-brand-700 hover:underline"
                      >
                        {c.name}
                      </Link>
                      <p className="font-mono text-xs text-slate-500">{c.childCode ?? "No child ID"}</p>
                      {c.risks.length > 0 && (
                        <p className="mt-0.5 flex items-center gap-1 text-xs font-medium text-amber-800">
                          <AlertTriangle className="h-3 w-3 shrink-0" aria-hidden />
                          {c.risks.map((r) => RISK_LABELS[r]).join(", ")}
                        </p>
                      )}
                    </td>
                    <td className="whitespace-nowrap px-4 py-3 text-slate-700">
                      {ageLabel(c.dob)}
                      <p className="text-xs text-slate-500">{genderLabel(c.gender)}</p>
                    </td>
                    <td className="px-4 py-3">
                      <p className="text-slate-800">{c.parentName || "—"}</p>
                      <p className="text-xs text-slate-500">{c.parentPhone || "—"}</p>
                    </td>
                    <td className="px-4 py-3 text-slate-700">
                      {c.village ?? "—"}
                      {c.district && <p className="text-xs text-slate-500">{c.district}</p>}
                      <AshaLine c={c} />
                    </td>
                    <td className="px-4 py-3">
                      <ResultBadge result={c.status} />
                      {c.lastScreening && (
                        <p className="mt-1 whitespace-nowrap text-xs text-slate-500">
                          {TEST_NAME[c.lastScreening.type]} · {formatDate(c.lastScreening.date)}
                        </p>
                      )}
                    </td>
                    <td className={cn("px-4 py-3 text-sm", step.urgent ? "font-semibold text-rose-700" : "text-slate-700")}>
                      {step.text}
                    </td>
                    <td className="px-4 py-3 text-right">
                      <ChevronRight className="inline h-5 w-5 text-slate-400" aria-hidden />
                    </td>
                  </tr>
                );
              })
            )}
          </Table>
        </div>
        <Pagination page={page} pageSize={PAGE} total={filtered.length} onPage={setPage} />
      </Card>
    </>
  );
}

/** The ASHA worker who looks after the baby, or a warning when there is none. */
function AshaLine({ c }: { c: ChildRow }) {
  if (needsAsha(c)) {
    return (
      <p className="mt-0.5 flex items-center gap-1 text-xs font-medium text-amber-800">
        <UserX className="h-3 w-3 shrink-0" aria-hidden />
        {c.assignedAsha?.disabled ? "ASHA worker disabled" : "No ASHA worker"}
      </p>
    );
  }
  return c.ashaName ? <p className="mt-0.5 text-xs text-slate-500">ASHA: {c.ashaName}</p> : null;
}

function MobileSkeleton() {
  return (
    <div className="divide-y divide-line">
      {Array.from({ length: 5 }).map((_, i) => (
        <div key={i} className="space-y-2 px-4 py-4">
          <div className="h-4 w-1/2 animate-pulse rounded bg-slate-100" />
          <div className="h-3 w-3/4 animate-pulse rounded bg-slate-100" />
        </div>
      ))}
    </div>
  );
}
