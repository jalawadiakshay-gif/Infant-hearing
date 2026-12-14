"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { AlertTriangle, Download, Hospital, Pencil } from "lucide-react";
import {
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  FilterChips,
  Notice,
  OutcomeBadge,
  PageHeader,
  Pagination,
  ReferralStatusBadge,
  RefreshButton,
  SearchInput,
  SkeletonRows,
  Table,
} from "@/components/ui";
import ReferralDialog from "@/components/referral-dialog";
import { useIsAdmin } from "@/components/auth-provider";
import { REFERRAL_OUTCOME_LABELS, REFERRAL_STATUS_LABELS } from "@/lib/analytics";
import { useApi } from "@/lib/use-api";
import { cn, downloadCsv, formatDate, todayStamp } from "@/lib/utils";
import type { ReferralRow } from "@/lib/types";

const PAGE = 25;
type View = "action" | "progress" | "closed" | "all" | "waiting14";

const inView = (r: ReferralRow, v: View) => {
  switch (v) {
    case "action":
      return r.status === "pending";
    case "progress":
      return r.status === "scheduled" || r.status === "visited" || r.status === "tested";
    case "closed":
      return r.status === "resolved";
    case "waiting14":
      return r.status === "pending" && r.daysOpen >= 14;
    default:
      return true;
  }
};

export default function ReferralsPage() {
  const { data, error, loading, reload } = useApi<{ referrals: ReferralRow[] }>("/api/referrals");
  const [search, setSearch] = useState("");
  const [view, setView] = useState<View>("action");
  const [page, setPage] = useState(0);
  const [editing, setEditing] = useState<ReferralRow | null>(null);
  const isAdmin = useIsAdmin(); // read-only viewers cannot update referrals

  const all = useMemo(() => data?.referrals ?? [], [data]);
  const count = (v: View) => all.filter((r) => inView(r, v)).length;
  const waiting14 = count("waiting14");

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return all
      .filter((r) => {
        if (!inView(r, view)) return false;
        if (!q) return true;
        return [r.childName, r.childCode, r.hospital, r.ashaName, r.village, r.district, r.parentPhone]
          .filter(Boolean)
          .some((v) => String(v).toLowerCase().includes(q));
      })
      // Open referrals: longest waiting first. Closed: most recent first.
      .sort((a, b) => (a.status === "resolved" ? 1 : 0) - (b.status === "resolved" ? 1 : 0) || b.daysOpen - a.daysOpen);
  }, [all, search, view]);
  const rows = filtered.slice(page * PAGE, (page + 1) * PAGE);
  const reset = <T,>(set: (v: T) => void) => (v: T) => {
    set(v);
    setPage(0);
  };

  const exportCsv = () =>
    downloadCsv(
      `Baalshravya_hospital_referrals_${todayStamp()}.csv`,
      ["Referred on", "Days since referral", "Baby", "Child ID", "Village", "District", "Parent phone", "Hospital", "Step",
        "Hospital test result", "ASHA worker", "Reason", "Notes"],
      filtered.map((r) => [
        formatDate(r.date),
        r.daysOpen,
        r.childName,
        r.childCode,
        r.village,
        r.district,
        r.parentPhone,
        r.hospital,
        REFERRAL_STATUS_LABELS[r.status],
        r.outcome ? REFERRAL_OUTCOME_LABELS[r.outcome] : "",
        r.ashaName,
        r.reason,
        r.notes,
      ]),
    );

  return (
    <>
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
        title="Hospital referrals"
        subtitle="Babies sent for a hospital hearing test (OAE / ABR). Goal: tested by 3 months of age."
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

      {waiting14 > 0 && view !== "waiting14" && (
        <div className="mb-4">
          <Notice tone="refer">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <span>
                <b>
                  {waiting14} {waiting14 === 1 ? "baby has" : "babies have"}
                </b>{" "}
                waited more than 14 days for a hospital appointment.
              </span>
              <Button onClick={() => reset(setView)("waiting14")}>Show them</Button>
            </div>
          </Notice>
        </div>
      )}

      <Card className="mb-4">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center">
          <FilterChips<View>
            value={view}
            onChange={reset(setView)}
            options={[
              { value: "action", label: "Needs appointment", count: count("action") },
              { value: "progress", label: "In progress", count: count("progress") },
              { value: "closed", label: "Closed", count: count("closed") },
              { value: "all", label: "All", count: all.length },
              ...(view === "waiting14" ? [{ value: "waiting14" as View, label: "Waiting 14+ days", count: waiting14 }] : []),
            ]}
          />
          <SearchInput
            value={search}
            onChange={reset(setSearch)}
            placeholder="Search by baby, child ID, hospital, ASHA worker or phone"
            className="flex-1"
          />
        </div>
        <p className="mt-3 text-xs text-slate-500">
          Steps: Waiting for appointment → Appointment fixed → Visited hospital → Hospital test done → Closed.
          {isAdmin && " Use “Update” to record each step and the hospital result."}
        </p>
      </Card>

      <Card padded={false}>
        <Table head={["Referred", "Baby", "Hospital", "Step", "Hospital result", "Contact", ""]}>
          {loading && !data ? (
            <SkeletonRows rows={6} cols={7} />
          ) : filtered.length === 0 ? (
            <tr>
              <td colSpan={7}>
                <EmptyState
                  icon={Hospital}
                  title={all.length === 0 ? "No hospital referrals yet" : "No referrals in this list"}
                  message={all.length === 0 ? "A referral is made automatically when a BOA hearing test result is Refer." : undefined}
                />
              </td>
            </tr>
          ) : (
            rows.map((r) => {
              const late = r.status === "pending" && r.daysOpen >= 14;
              return (
                <tr key={r.referralId} className="border-b border-line align-top last:border-0">
                  <td className="whitespace-nowrap px-4 py-3">
                    {formatDate(r.date)}
                    <p className={cn("text-xs", late ? "font-semibold text-rose-700" : "text-slate-500")}>
                      {late && <AlertTriangle className="mr-1 inline h-3 w-3" aria-hidden />}
                      {r.daysOpen} day{r.daysOpen === 1 ? "" : "s"} ago
                    </p>
                  </td>
                  <td className="px-4 py-3">
                    <Link href={`/children/${r.childId}`} className="font-semibold text-brand-700 hover:underline">
                      {r.childName ?? "Unknown baby"}
                    </Link>
                    <p className="text-xs text-slate-500">{[r.childCode, r.village].filter(Boolean).join(" · ") || "—"}</p>
                  </td>
                  <td className="px-4 py-3 text-slate-800">{r.hospital || <span className="text-slate-400">Not chosen yet</span>}</td>
                  <td className="px-4 py-3">
                    <ReferralStatusBadge status={r.status} />
                  </td>
                  <td className="px-4 py-3">
                    <OutcomeBadge outcome={r.outcome} />
                  </td>
                  <td className="px-4 py-3 text-slate-700">
                    {r.ashaName ? `ASHA: ${r.ashaName}` : "—"}
                    {r.parentPhone && (
                      <p className="text-xs">
                        <a href={`tel:${r.parentPhone}`} className="text-brand-700 hover:underline">
                          Parent: {r.parentPhone}
                        </a>
                      </p>
                    )}
                  </td>
                  <td className="px-4 py-3 text-right">
                    {isAdmin && (
                      <Button icon={Pencil} onClick={() => setEditing(r)} className="h-8 px-3 text-xs">
                        Update
                      </Button>
                    )}
                  </td>
                </tr>
              );
            })
          )}
        </Table>
        <Pagination page={page} pageSize={PAGE} total={filtered.length} onPage={setPage} />
      </Card>
    </>
  );
}
