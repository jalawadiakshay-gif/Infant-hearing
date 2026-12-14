"use client";

import { useMemo, useState } from "react";
import { History } from "lucide-react";
import {
  Badge,
  Card,
  EmptyState,
  ErrorNotice,
  FilterChips,
  PageHeader,
  Pagination,
  RefreshButton,
  SkeletonRows,
  Table,
} from "@/components/ui";
import { DELETION_REASONS, isDeletionReason } from "@/lib/account-delete";
import { plural } from "@/lib/labels";
import { REMINDER_LANGUAGES } from "@/lib/visit-reminders";
import { useApi } from "@/lib/use-api";
import { formatDateTime } from "@/lib/utils";
import type { AuditAction, AuditEntry } from "@/lib/types";

const PAGE = 50;
/** Column headings of the log table (also shown while it loads). */
const HEAD = ["When", "Who", "What", "Account / record"];

const ACTIONS: Record<AuditAction, { label: string; tone: "brand" | "care" | "pass" | "monitor" | "refer" | "neutral" }> = {
  "asha.create": { label: "ASHA account created", tone: "pass" },
  "asha.pinReset": { label: "ASHA PIN reset", tone: "brand" },
  "asha.disable": { label: "ASHA account disabled", tone: "monitor" },
  "asha.enable": { label: "ASHA account enabled", tone: "pass" },
  "asha.edit": { label: "ASHA details changed", tone: "neutral" },
  "asha.delete": { label: "ASHA account deleted", tone: "refer" },
  "asha.remind": { label: "Overdue-visit reminder sent", tone: "care" },
  "staff.add": { label: "Dashboard viewer added", tone: "brand" },
  "staff.remove": { label: "Dashboard viewer removed", tone: "monitor" },
  "account.delete": { label: "Parent account deleted", tone: "refer" },
  "child.assignAsha": { label: "Baby's ASHA worker changed", tone: "care" },
  "app.config": { label: "App update settings changed", tone: "brand" },
  "report.open": { label: "Screening report opened", tone: "neutral" },
};

type View = "changes" | "reports" | "all";

/** Extra facts saved with an entry, in plain words. */
function detailText(e: AuditEntry): string {
  const d = e.details ?? {};
  if (e.action === "account.delete") {
    const reason = isDeletionReason(d.reason) ? DELETION_REASONS[d.reason] : "";
    const n = (v: unknown) => (typeof v === "number" ? v : 0);
    const parts = [
      plural(n(d.babies), "baby", "babies"),
      plural(n(d.screenings), "screening"),
      plural(n(d.visits), "home visit"),
      plural(n(d.referrals), "referral"),
    ];
    return [reason, parts.join(", ")].filter(Boolean).join(" — ");
  }
  if (e.action === "asha.edit" && typeof d.fields === "string") return `Changed: ${d.fields}`;
  if (e.action === "staff.add") {
    const sees = typeof d.district === "string" && d.district ? `Sees ${d.district} district` : "Sees all districts";
    return [typeof d.title === "string" ? d.title : "", sees].filter(Boolean).join(" — ");
  }
  if (e.action === "asha.remind") {
    const lang = REMINDER_LANGUAGES.find((l) => l.value === d.language)?.label;
    return [typeof d.visits === "number" ? plural(d.visits, "overdue visit") : "", lang ? `in ${lang}` : ""].filter(Boolean).join(" ");
  }
  if (e.action === "app.config") {
    const min = typeof d.minBuild === "number" ? `oldest allowed: build ${d.minBuild}` : "no oldest build";
    return `Newest: ${d.latestVersion} (build ${d.latestBuild}), ${min}`;
  }
  if (e.action === "child.assignAsha") {
    const moved = (typeof d.visitsMoved === "number" ? d.visitsMoved : 0) + (typeof d.referralsMoved === "number" ? d.referralsMoved : 0);
    const to = d.to === "nobody" ? "No ASHA worker" : `Now: ${d.to}`;
    const from = d.from && d.from !== "nobody" ? ` (was ${d.from})` : "";
    return `${to}${from}${moved ? ` — ${plural(moved, "open task")} moved` : ""}`;
  }
  return "";
}

export default function ActivityPage() {
  const { data, error, loading, reload } = useApi<{ entries: AuditEntry[] }>("/api/audit");
  const [view, setView] = useState<View>("changes");
  const [page, setPage] = useState(0);

  const all = useMemo(() => data?.entries ?? [], [data]);
  const filtered = useMemo(
    () =>
      view === "all"
        ? all
        : view === "reports"
          ? all.filter((e) => e.action === "report.open")
          : all.filter((e) => e.action !== "report.open"),
    [all, view],
  );
  const rows = filtered.slice(page * PAGE, (page + 1) * PAGE);

  return (
    <>
      <PageHeader
        title="Activity log"
        subtitle="Who changed accounts or opened babies' reports in this dashboard (latest 300 entries)."
        actions={<RefreshButton onClick={reload} loading={loading} />}
      />
      {error && <ErrorNotice message={error} onRetry={reload} />}
      <Card padded={false}>
        <div className="border-b border-line p-4">
          <FilterChips
            value={view}
            onChange={(v) => {
              setView(v);
              setPage(0);
            }}
            options={[
              { value: "changes", label: "Account changes", count: all.filter((e) => e.action !== "report.open").length },
              { value: "reports", label: "Reports opened", count: all.filter((e) => e.action === "report.open").length },
              { value: "all", label: "Everything", count: all.length },
            ]}
          />
        </div>
        {loading && !data ? (
          <Table head={HEAD}>
            <SkeletonRows rows={6} cols={4} />
          </Table>
        ) : filtered.length === 0 ? (
          <EmptyState
            icon={History}
            title="Nothing recorded yet"
            message="Creating, changing or deleting accounts and opening screening reports is recorded here."
          />
        ) : (
          <>
            <Table head={HEAD}>
              {rows.map((e) => {
                const meta = ACTIONS[e.action] ?? { label: e.action, tone: "neutral" as const };
                const detail = detailText(e);
                return (
                  <tr key={e.id} className="border-b border-line last:border-0">
                    <td className="whitespace-nowrap px-4 py-3 text-slate-700">{formatDateTime(e.at)}</td>
                    <td className="px-4 py-3 text-slate-700">{e.actorEmail ?? "—"}</td>
                    <td className="px-4 py-3">
                      <Badge tone={meta.tone}>{meta.label}</Badge>
                    </td>
                    <td className="px-4 py-3 text-slate-700">
                      <p>{e.targetLabel ?? "—"}</p>
                      {detail && <p className="text-xs text-slate-500">{detail}</p>}
                    </td>
                  </tr>
                );
              })}
            </Table>
            <Pagination page={page} pageSize={PAGE} total={filtered.length} onPage={setPage} />
          </>
        )}
      </Card>
    </>
  );
}
