"use client";

import { useMemo, useState } from "react";
import { CheckCircle2, ShieldCheck, Trash2, UserX } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  Field,
  Modal,
  Notice,
  PageHeader,
  Pagination,
  RefreshButton,
  SearchInput,
  Select,
  SkeletonRows,
  Table,
  inputClass,
} from "@/components/ui";
import { CONFIRM_WORD, DELETION_REASONS, type DeletionReason } from "@/lib/account-delete";
import { plural } from "@/lib/labels";
import { sendJson, useApi } from "@/lib/use-api";
import { formatDate } from "@/lib/utils";
import type { ParentAccountRow } from "@/lib/types";

const PAGE = 25;

type Deleted = { babies: number; screenings: number; visits: number; referrals: number };

export default function AccountDeletionPage() {
  const { data, error, loading, reload } = useApi<{ parents: ParentAccountRow[]; requests: number }>(
    "/api/account-deletion",
  );
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(0);
  const [target, setTarget] = useState<ParentAccountRow | null>(null);
  const [done, setDone] = useState<Deleted | null>(null);

  const parents = useMemo(() => data?.parents ?? [], [data]);
  const requests = parents.filter((p) => p.deletionRequestedAt);
  const others = useMemo(() => {
    const q = search.trim().toLowerCase();
    const rest = parents.filter((p) => !p.deletionRequestedAt);
    if (!q) return rest;
    return rest.filter((p) => [p.name, p.phone, p.email].filter(Boolean).some((v) => String(v).toLowerCase().includes(q)));
  }, [parents, search]);
  const rows = others.slice(page * PAGE, (page + 1) * PAGE);

  return (
    <>
      <PageHeader
        title="Account deletion"
        subtitle="Parents can ask for their account and their babies' records to be deleted. Deleting cannot be undone."
        actions={<RefreshButton onClick={reload} loading={loading} />}
      />

      <div className="space-y-6">
        <Notice icon={ShieldCheck}>
          <p>
            Parents ask in the app (<strong>Profile → Delete my account</strong>) and their request appears below. Someone
            who no longer has the app can ask by e-mail, phone or in person: first make sure the request really comes from
            the parent, then find the account under <strong>Other parent accounts</strong>.
          </p>
          <p className="mt-2">
            Deleting removes the sign-in, the profile, the babies the parent added, and all their screenings, PDF reports,
            videos, home visits and referrals. Babies registered by ASHA workers are not affected. ASHA worker accounts are
            managed on the ASHA workers page.
          </p>
        </Notice>

        {done && (
          <Notice tone="pass" icon={CheckCircle2}>
            Account deleted, with {plural(done.babies, "baby", "babies")}, {plural(done.screenings, "screening")},{" "}
            {plural(done.visits, "home visit")} and {plural(done.referrals, "referral")}.
          </Notice>
        )}

        {error && <ErrorNotice message={error} onRetry={reload} />}

        <Card
          title="Requests from the app"
          subtitle={loading ? undefined : requests.length === 0 ? "No requests waiting" : `${requests.length} waiting`}
          padded={false}
        >
          {loading && !data ? (
            <Table head={accountHead(true)}>
              <SkeletonRows rows={2} cols={5} />
            </Table>
          ) : requests.length === 0 ? (
            <EmptyState icon={UserX} title="No deletion requests" message="Requests made in the app will appear here." />
          ) : (
            <AccountTable rows={requests} onDelete={setTarget} showRequested />
          )}
        </Card>

        <Card title="Other parent accounts" subtitle="For requests by e-mail, phone or in person" padded={false}>
          <div className="border-b border-line p-4">
            <SearchInput
              value={search}
              onChange={(v) => {
                setSearch(v);
                setPage(0);
              }}
              placeholder="Search by name, phone or e-mail"
              className="max-w-md"
            />
          </div>
          {loading && !data ? (
            <Table head={accountHead()}>
              <SkeletonRows rows={4} cols={5} />
            </Table>
          ) : others.length === 0 ? (
            <EmptyState icon={UserX} title={search ? "No matching parent accounts" : "No other parent accounts"} />
          ) : (
            <>
              <AccountTable rows={rows} onDelete={setTarget} />
              <Pagination page={page} pageSize={PAGE} total={others.length} onPage={setPage} />
            </>
          )}
        </Card>
      </div>

      {target && (
        <DeleteDialog
          account={target}
          onClose={() => setTarget(null)}
          onDeleted={(d) => {
            setTarget(null);
            setDone(d);
            reload();
          }}
        />
      )}
    </>
  );
}

/** Column headings of the account tables (also shown while they load). */
function accountHead(showRequested?: boolean) {
  return ["Parent", "Phone", showRequested ? "Asked on" : "Joined", "Records", ""];
}

function AccountTable({
  rows,
  onDelete,
  showRequested,
}: {
  rows: ParentAccountRow[];
  onDelete: (p: ParentAccountRow) => void;
  showRequested?: boolean;
}) {
  return (
    <Table head={accountHead(showRequested)}>
      {rows.map((p) => (
        <tr key={p.uid} className="border-b border-line last:border-0">
          <td className="px-4 py-3">
            <p className="font-medium text-ink">{p.name || "Name not given"}</p>
            {p.email && <p className="text-xs text-slate-500">{p.email}</p>}
          </td>
          <td className="whitespace-nowrap px-4 py-3 text-slate-700">{p.phone || "—"}</td>
          <td className="whitespace-nowrap px-4 py-3 text-slate-700">
            {showRequested ? <Badge tone="refer">{formatDate(p.deletionRequestedAt)}</Badge> : formatDate(p.createdAt)}
          </td>
          <td className="whitespace-nowrap px-4 py-3 text-slate-700">
            {plural(p.babies, "baby", "babies")} · {plural(p.screenings, "screening")}
          </td>
          <td className="px-4 py-3 text-right">
            <Button variant="danger" icon={Trash2} onClick={() => onDelete(p)}>
              Delete…
            </Button>
          </td>
        </tr>
      ))}
    </Table>
  );
}

function DeleteDialog({
  account,
  onClose,
  onDeleted,
}: {
  account: ParentAccountRow;
  onClose: () => void;
  onDeleted: (d: Deleted) => void;
}) {
  const [reason, setReason] = useState<DeletionReason>(account.deletionRequestedAt ? "app_request" : "contact_request");
  const [confirm, setConfirm] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const ready = confirm.trim() === CONFIRM_WORD && !busy;

  const run = async () => {
    setBusy(true);
    setError("");
    try {
      const res = await sendJson<{ deleted: Deleted }>("/api/account-deletion", "POST", {
        uid: account.uid,
        reason,
        confirm: confirm.trim(),
      });
      onDeleted(res.deleted);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not delete the account");
      setBusy(false);
    }
  };

  return (
    <Modal
      title="Delete this account?"
      onClose={busy ? () => {} : onClose}
      footer={
        <>
          <Button onClick={onClose} disabled={busy}>
            Cancel
          </Button>
          <Button
            variant="danger"
            icon={Trash2}
            loading={busy}
            disabled={!ready}
            onClick={run}
            className="border-rose-600 bg-rose-600 text-white hover:bg-rose-700 disabled:opacity-50"
          >
            Delete for ever
          </Button>
        </>
      }
    >
      <div className="space-y-4 text-sm">
        <p className="text-slate-700">
          <strong className="text-ink">{account.name || "This parent"}</strong>
          {account.phone ? ` (${account.phone})` : ""} — {plural(account.babies, "baby", "babies")} and{" "}
          {plural(account.screenings, "screening")} with their reports, videos, home visits and referrals will be deleted.
          This cannot be undone.
        </p>
        <p className="text-slate-600">
          The app also removes the copy kept on the parent&apos;s phone the next time the phone is online with the app open.
        </p>
        <Field label="Why is it being deleted?">
          <Select
            value={reason}
            onChange={(v) => setReason(v as DeletionReason)}
            label="Why is it being deleted?"
            className="w-full"
            options={Object.entries(DELETION_REASONS).map(([value, label]) => ({ value, label }))}
          />
        </Field>
        <Field label={`Type ${CONFIRM_WORD} to confirm`}>
          <input
            className={inputClass}
            value={confirm}
            onChange={(e) => setConfirm(e.target.value)}
            autoComplete="off"
            spellCheck={false}
            aria-label={`Type ${CONFIRM_WORD} to confirm`}
          />
        </Field>
        {error && (
          <p role="alert" className="rounded-lg border border-rose-200 bg-rose-50 p-3 text-rose-800">
            {error}
          </p>
        )}
      </div>
    </Modal>
  );
}
