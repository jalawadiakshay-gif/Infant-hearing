"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { Ban, CheckCircle2, KeyRound, Pencil, UserPlus, Users } from "lucide-react";
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  Field,
  inputClass,
  Modal,
  Notice,
  PageHeader,
  RefreshButton,
  SearchInput,
  SkeletonRows,
  Table,
} from "@/components/ui";
import { sendJson, useApi } from "@/lib/use-api";
import { cn, formatRelativeDate, pct } from "@/lib/utils";
import type { AshaPerformance } from "@/lib/types";

interface WorkerForm {
  name: string;
  phone: string;
  ashaId: string;
  pin: string;
  district: string;
  village: string;
  phc: string;
}

const EMPTY: WorkerForm = { name: "", phone: "", ashaId: "", pin: "", district: "", village: "", phc: "" };

function randomPin(): string {
  const a = new Uint32Array(1);
  crypto.getRandomValues(a);
  let pin = String(a[0] % 1_000_000).padStart(6, "0");
  // Avoid trivially guessable PINs.
  if (/^(\d)\1{5}$/.test(pin) || "0123456789".includes(pin) || "9876543210".includes(pin)) pin = randomPin();
  return pin;
}

type Dialog =
  | { kind: "add" }
  | { kind: "edit"; worker: AshaPerformance }
  | { kind: "pin"; worker: AshaPerformance; pin: string }
  | { kind: "disable"; worker: AshaPerformance };

export default function AshaWorkersPage() {
  const { data, error, loading, reload } = useApi<{ workers: AshaPerformance[] }>("/api/asha");
  const [search, setSearch] = useState("");
  const [dialog, setDialog] = useState<Dialog | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const workers = useMemo(() => data?.workers ?? [], [data]);
  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return workers;
    return workers.filter((w) =>
      [w.name, w.ashaId, w.phone, w.district, w.village, w.phc].filter(Boolean).some((v) => String(v).toLowerCase().includes(q)),
    );
  }, [workers, search]);

  const done = (message: string) => {
    setDialog(null);
    setNotice(message);
    reload();
  };

  return (
    <>
      {dialog?.kind === "add" && <WorkerDialog onClose={() => setDialog(null)} onDone={done} />}
      {dialog?.kind === "edit" && (
        <WorkerDialog
          worker={dialog.worker}
          onClose={() => setDialog(null)}
          onDone={done}
          onToggleDisabled={() => setDialog({ kind: "disable", worker: dialog.worker })}
        />
      )}
      {dialog?.kind === "pin" && <PinDialog worker={dialog.worker} pin={dialog.pin} onClose={() => setDialog(null)} onDone={done} />}
      {dialog?.kind === "disable" && <DisableDialog worker={dialog.worker} onClose={() => setDialog(null)} onDone={done} />}

      <PageHeader
        title="ASHA workers"
        subtitle={
          data
            ? `${workers.length} accounts. Workers sign in to the mobile app with their ASHA ID and 6-digit PIN.`
            : "Field worker accounts and the work they have done"
        }
        actions={
          <>
            <RefreshButton onClick={reload} loading={loading} />
            <Button variant="primary" icon={UserPlus} onClick={() => setDialog({ kind: "add" })}>
              Add ASHA worker
            </Button>
          </>
        }
      />

      {notice && (
        <div className="mb-4">
          <Notice tone="pass" icon={CheckCircle2}>
            <div className="flex items-start justify-between gap-3">
              <span>{notice}</span>
              <button type="button" className="text-sm font-semibold underline" onClick={() => setNotice(null)}>
                Dismiss
              </button>
            </div>
          </Notice>
        </div>
      )}
      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}

      <Card className="mb-4">
        <SearchInput value={search} onChange={setSearch} placeholder="Search by name, ASHA ID, phone, health centre, village or district" />
      </Card>

      <Card padded={false}>
        <Table head={["ASHA worker", "Area", "Babies", "Screenings", "Referrals", "Visits overdue", "Last screening", ""]}>
          {loading && !data ? (
            <SkeletonRows rows={5} cols={8} />
          ) : filtered.length === 0 ? (
            <tr>
              <td colSpan={8}>
                <EmptyState
                  icon={Users}
                  title={workers.length === 0 ? "No ASHA workers yet" : "No workers match this search"}
                  message={workers.length === 0 ? "Use “Add ASHA worker” to create the first account." : "Try another search."}
                />
              </td>
            </tr>
          ) : (
            filtered.map((w) => (
              <tr key={w.uid} className={cn("border-b border-line align-top last:border-0", w.disabled && "bg-slate-50 text-slate-500")}>
                <td className="px-4 py-3">
                  <p className="font-semibold text-ink">
                    {w.name}
                    {w.disabled && (
                      <Badge tone="refer" className="ml-2">
                        Disabled
                      </Badge>
                    )}
                  </p>
                  <p className="font-mono text-xs text-slate-500">{w.ashaId ?? "No ASHA ID"}</p>
                  <p className="text-xs text-slate-500">{w.phone}</p>
                </td>
                <td className="px-4 py-3 text-slate-700">
                  {w.phc ?? "—"}
                  <p className="text-xs text-slate-500">{[w.village, w.district].filter(Boolean).join(", ") || "—"}</p>
                </td>
                <td className="px-4 py-3">
                  <Link href={`/children?asha=${w.uid}`} className="font-semibold text-brand-700 hover:underline">
                    {w.childrenRegistered}
                  </Link>
                  <span className="text-slate-500"> ({pct(w.childrenScreened, w.childrenRegistered)} screened)</span>
                </td>
                <td className="px-4 py-3">{w.screeningsDone}</td>
                <td className="px-4 py-3">
                  {w.referralsMade}
                  {w.pendingReferrals > 0 && <p className="text-xs font-semibold text-rose-700">{w.pendingReferrals} need an appointment</p>}
                </td>
                <td className="px-4 py-3">{w.overdueVisits > 0 ? <Badge tone="refer">{w.overdueVisits}</Badge> : 0}</td>
                <td className="whitespace-nowrap px-4 py-3 text-slate-700">{w.lastActivity ? formatRelativeDate(w.lastActivity) : "Never"}</td>
                <td className="px-4 py-3">
                  <div className="flex flex-wrap justify-end gap-1">
                    <Button variant="ghost" icon={Pencil} className="h-8 px-2.5 text-xs" onClick={() => setDialog({ kind: "edit", worker: w })}>
                      Edit
                    </Button>
                    <Button
                      variant="ghost"
                      icon={KeyRound}
                      className="h-8 px-2.5 text-xs"
                      onClick={() => setDialog({ kind: "pin", worker: w, pin: randomPin() })}
                    >
                      Reset PIN
                    </Button>
                  </div>
                </td>
              </tr>
            ))
          )}
        </Table>
      </Card>
    </>
  );
}

function WorkerDialog({
  worker,
  onClose,
  onDone,
  onToggleDisabled,
}: {
  worker?: AshaPerformance;
  onClose: () => void;
  onDone: (m: string) => void;
  onToggleDisabled?: () => void;
}) {
  const editing = !!worker;
  const [form, setForm] = useState<WorkerForm>(
    worker
      ? {
          name: worker.name,
          phone: worker.phone,
          ashaId: worker.ashaId ?? "",
          pin: "",
          district: worker.district ?? "",
          village: worker.village ?? "",
          phc: worker.phc ?? "",
        }
      : { ...EMPTY, pin: randomPin() },
  );
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const set = (k: keyof WorkerForm) => (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value });

  const valid =
    form.name.trim() !== "" && /^[6-9]\d{9}$/.test(form.phone) && (editing || (/^[A-Za-z0-9_-]{3,32}$/.test(form.ashaId) && /^\d{6}$/.test(form.pin)));

  const save = async () => {
    setSaving(true);
    setErr(null);
    try {
      if (editing) {
        await sendJson("/api/asha", "PATCH", {
          uid: worker!.uid,
          name: form.name,
          phone: form.phone,
          phc: form.phc,
          village: form.village,
          district: form.district,
        });
        onDone(`Details of ${form.name} updated.`);
      } else {
        const res = await sendJson<{ ashaId: string }>("/api/asha", "POST", form);
        onDone(`Account created. Give ${form.name} these sign-in details privately: ASHA ID ${res.ashaId} · PIN ${form.pin}`);
      }
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Could not save");
      setSaving(false);
    }
  };

  return (
    <Modal
      title={editing ? "Edit ASHA worker" : "Add ASHA worker"}
      onClose={onClose}
      footer={
        <>
          {editing && onToggleDisabled && (
            <Button
              variant={worker!.disabled ? "ghost" : "danger"}
              icon={worker!.disabled ? CheckCircle2 : Ban}
              onClick={onToggleDisabled}
              className="mr-auto"
            >
              {worker!.disabled ? "Enable account" : "Disable account"}
            </Button>
          )}
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="primary" onClick={save} loading={saving} disabled={!valid}>
            {editing ? "Save changes" : "Create account"}
          </Button>
        </>
      }
    >
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <div className="sm:col-span-2">
          <Field label="Full name *">
            <input className={inputClass} value={form.name} onChange={set("name")} autoFocus />
          </Field>
        </div>
        <Field label="ASHA ID *" hint={editing ? "The ASHA ID cannot be changed." : "Letters, digits, - or _"}>
          <input
            className={cn(inputClass, editing && "bg-slate-50 text-slate-500")}
            value={form.ashaId}
            disabled={editing}
            placeholder="ASHA-1042"
            onChange={(e) => setForm({ ...form, ashaId: e.target.value.toUpperCase() })}
          />
        </Field>
        <Field label="Mobile number *">
          <input
            className={inputClass}
            inputMode="numeric"
            maxLength={10}
            value={form.phone}
            onChange={(e) => setForm({ ...form, phone: e.target.value.replace(/\D/g, "") })}
          />
        </Field>
        {!editing && (
          <Field label="6-digit PIN *" hint="Share the PIN privately with the worker.">
            <div className="flex gap-2">
              <input
                className={cn(inputClass, "font-mono")}
                inputMode="numeric"
                maxLength={6}
                value={form.pin}
                onChange={(e) => setForm({ ...form, pin: e.target.value.replace(/\D/g, "") })}
              />
              <Button onClick={() => setForm({ ...form, pin: randomPin() })}>New</Button>
            </div>
          </Field>
        )}
        <Field label="Health centre (PHC / sub-centre)">
          <input className={inputClass} value={form.phc} onChange={set("phc")} />
        </Field>
        <Field label="Village">
          <input className={inputClass} value={form.village} onChange={set("village")} />
        </Field>
        <Field label="District">
          <input className={inputClass} value={form.district} onChange={set("district")} />
        </Field>
      </div>
      {err && (
        <div className="mt-4">
          <ErrorNotice message={err} />
        </div>
      )}
    </Modal>
  );
}

function PinDialog({ worker, pin, onClose, onDone }: { worker: AshaPerformance; pin: string; onClose: () => void; onDone: (m: string) => void }) {
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const confirm = async () => {
    setSaving(true);
    setErr(null);
    try {
      await sendJson("/api/asha", "PATCH", { uid: worker.uid, pin });
      onDone(`New PIN for ${worker.name} (${worker.ashaId ?? "no ASHA ID"}): ${pin}. Share it privately.`);
    } catch (e) {
      setErr(e instanceof Error ? e.message : "PIN reset failed");
      setSaving(false);
    }
  };
  return (
    <Modal
      title="Reset PIN"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="primary" onClick={confirm} loading={saving}>
            Reset PIN
          </Button>
        </>
      }
    >
      <p className="text-sm text-slate-700">
        The PIN of <span className="font-semibold">{worker.name}</span> will be changed to:
      </p>
      <p className="my-4 text-center font-mono text-3xl font-bold tracking-widest text-ink">{pin}</p>
      <p className="text-sm text-slate-600">The old PIN stops working immediately. The worker can change it later in the app (Profile → Change PIN).</p>
      {err && (
        <div className="mt-4">
          <ErrorNotice message={err} />
        </div>
      )}
    </Modal>
  );
}

function DisableDialog({ worker, onClose, onDone }: { worker: AshaPerformance; onClose: () => void; onDone: (m: string) => void }) {
  const disable = !worker.disabled;
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const confirm = async () => {
    setSaving(true);
    setErr(null);
    try {
      await sendJson("/api/asha", "PATCH", { uid: worker.uid, disabled: disable });
      onDone(disable ? `${worker.name} can no longer sign in.` : `${worker.name} can sign in again.`);
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Update failed");
      setSaving(false);
    }
  };
  return (
    <Modal
      title={disable ? "Disable account" : "Enable account"}
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>Cancel</Button>
          <Button variant={disable ? "danger" : "primary"} onClick={confirm} loading={saving}>
            {disable ? "Disable" : "Enable"}
          </Button>
        </>
      }
    >
      <p className="text-sm text-slate-700">
        {disable
          ? `${worker.name} will not be able to sign in to the app. The babies and records they registered stay unchanged.`
          : `${worker.name} will be able to sign in again with their ASHA ID and PIN.`}
      </p>
      {err && (
        <div className="mt-4">
          <ErrorNotice message={err} />
        </div>
      )}
    </Modal>
  );
}
