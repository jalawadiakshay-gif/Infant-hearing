"use client";

import { useState } from "react";
import { CheckCircle2, Copy, Mail, ShieldCheck, Trash2, UserCog, UserPlus } from "lucide-react";
import {
  Button,
  Card,
  EmptyState,
  ErrorNotice,
  Field,
  Modal,
  Notice,
  PageHeader,
  RefreshButton,
  Select,
  SkeletonRows,
  Table,
  inputClass,
} from "@/components/ui";
import { sendJson, useApi } from "@/lib/use-api";
import { formatDate, formatRelativeDate } from "@/lib/utils";
import type { DashboardUser } from "@/lib/types";

type StaffData = { viewers: DashboardUser[]; admins: string[]; districts: string[] };
type Added = { name: string; email: string; link: string; created: boolean };

/** Read-only dashboard accounts for doctors and district officials (administrators only). */
export default function DashboardUsersPage() {
  const { data, error, loading, reload } = useApi<StaffData>("/api/staff");
  const [adding, setAdding] = useState(false);
  const [removing, setRemoving] = useState<DashboardUser | null>(null);
  const [added, setAdded] = useState<Added | null>(null);
  const [removed, setRemoved] = useState<string | null>(null);
  const viewers = data?.viewers ?? [];

  return (
    <>
      <PageHeader
        title="Dashboard users"
        subtitle="Read-only access for doctors, audiologists and district health officials: they can open babies' records, reports and figures, but cannot change anything."
        actions={
          <>
            <RefreshButton onClick={reload} loading={loading} />
            <Button
              variant="primary"
              icon={UserPlus}
              disabled={!data}
              onClick={() => {
                setAdded(null);
                setRemoved(null);
                setAdding(true);
              }}
            >
              Add a viewer
            </Button>
          </>
        }
      />

      {error && (
        <div className="mb-4">
          <ErrorNotice message={error} onRetry={reload} />
        </div>
      )}
      {added && (
        <div className="mb-4">
          <AddedNotice added={added} onDismiss={() => setAdded(null)} />
        </div>
      )}
      {removed && (
        <div className="mb-4">
          <Notice tone="pass" icon={CheckCircle2}>
            Access removed for {removed}. They were signed out of the dashboard at once.
          </Notice>
        </div>
      )}

      <Card padded={false} title="Viewers" subtitle="Read-only">
        <Table head={["Name", "E-mail", "Sees", "Last sign-in", "Added", ""]}>
          {loading && !data ? (
            <SkeletonRows rows={3} cols={6} />
          ) : viewers.length === 0 ? (
            <tr>
              <td colSpan={6}>
                <EmptyState
                  icon={UserCog}
                  title="No viewers yet"
                  message="Use “Add a viewer” to give a doctor or district official read-only access."
                />
              </td>
            </tr>
          ) : (
            viewers.map((v) => (
              <tr key={v.uid} className="border-b border-line align-top last:border-0">
                <td className="px-4 py-3">
                  <p className="font-semibold text-ink">{v.name || "—"}</p>
                  {v.title && <p className="text-xs text-slate-500">{v.title}</p>}
                </td>
                <td className="px-4 py-3 text-slate-700">{v.email}</td>
                <td className="px-4 py-3 text-slate-700">{v.district ? `${v.district} district` : "All districts"}</td>
                <td className="whitespace-nowrap px-4 py-3 text-slate-700">
                  {v.lastSignIn ? formatRelativeDate(v.lastSignIn) : "Never"}
                </td>
                <td className="px-4 py-3 text-slate-700">
                  {formatDate(v.addedAt)}
                  {v.addedBy && <p className="text-xs text-slate-500">by {v.addedBy}</p>}
                </td>
                <td className="px-4 py-3 text-right">
                  <Button
                    variant="danger"
                    icon={Trash2}
                    className="h-8 px-2.5 text-xs"
                    onClick={() => {
                      setAdded(null);
                      setRemoved(null);
                      setRemoving(v);
                    }}
                  >
                    Remove access
                  </Button>
                </td>
              </tr>
            ))
          )}
        </Table>
      </Card>

      <Card className="mt-6" title="Administrators" subtitle="See and change everything">
        {data && data.admins.length > 0 ? (
          <ul className="space-y-1.5 text-sm text-slate-700">
            {data.admins.map((email) => (
              <li key={email} className="flex items-center gap-2">
                <ShieldCheck className="h-4 w-4 text-brand-600" aria-hidden />
                {email}
              </li>
            ))}
          </ul>
        ) : (
          <p className="text-sm text-slate-600">{data ? "None listed." : "—"}</p>
        )}
        <p className="mt-3 text-xs text-slate-500">
          Administrators are set on the dashboard server (the ADMIN_EMAILS setting) or with the admin custom claim, not on this
          page.
        </p>
      </Card>

      {adding && data && (
        <AddViewerDialog
          districts={data.districts}
          onClose={() => setAdding(false)}
          onAdded={(a) => {
            setAdding(false);
            setAdded(a);
            reload();
          }}
        />
      )}
      {removing && (
        <RemoveDialog
          viewer={removing}
          onClose={() => setRemoving(null)}
          onRemoved={() => {
            setRemoved(removing.name || removing.email);
            setRemoving(null);
            reload();
          }}
        />
      )}
    </>
  );
}

function AddViewerDialog({
  districts,
  onClose,
  onAdded,
}: {
  districts: string[];
  onClose: () => void;
  onAdded: (a: Added) => void;
}) {
  const [form, setForm] = useState({ name: "", email: "", title: "", district: "" });
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const set = (k: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement>) => setForm((f) => ({ ...f, [k]: e.target.value }));
  const valid = form.name.trim().length >= 2 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(form.email.trim());

  const save = async () => {
    setSaving(true);
    setErr(null);
    try {
      const res = await sendJson<{ resetLink: string; created: boolean }>("/api/staff", "POST", form);
      onAdded({ name: form.name.trim(), email: form.email.trim().toLowerCase(), link: res.resetLink, created: res.created });
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Could not give access");
      setSaving(false);
    }
  };

  return (
    <Modal
      title="Add a viewer"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="primary" icon={UserPlus} loading={saving} disabled={!valid} onClick={save}>
            Give read-only access
          </Button>
        </>
      }
    >
      <div className="space-y-4">
        <Field label="Name">
          <input className={inputClass} value={form.name} onChange={set("name")} placeholder="Dr. Meera Kulkarni" autoFocus />
        </Field>
        <Field label="E-mail" hint="They sign in to the dashboard with this address. Not an e-mail used in the mobile app.">
          <input className={inputClass} type="email" value={form.email} onChange={set("email")} placeholder="name@example.org" />
        </Field>
        <Field label="Job and workplace (optional)">
          <input className={inputClass} value={form.title} onChange={set("title")} placeholder="ENT surgeon, District Hospital" />
        </Field>
        <Field
          label="Sees"
          hint={
            form.district
              ? "Only babies looked after by ASHA workers of this district, with their reports and figures."
              : "Every baby in the programme."
          }
        >
          <Select
            value={form.district}
            onChange={(v) => setForm((f) => ({ ...f, district: v }))}
            options={[{ value: "", label: "All districts" }, ...districts.map((d) => ({ value: d, label: `${d} district` }))]}
            label="Sees"
            className="w-full"
          />
        </Field>
        {err && <ErrorNotice message={err} />}
      </div>
    </Modal>
  );
}

/** After adding: the link the person uses to choose a password, to copy or e-mail. */
function AddedNotice({ added, onDismiss }: { added: Added; onDismiss: () => void }) {
  const [copied, setCopied] = useState(false);
  const signIn = typeof window === "undefined" ? "/login" : `${window.location.origin}/login`;
  const body = [
    `Dear ${added.name},`,
    "",
    "You now have read-only access to the Baalshravya infant hearing programme dashboard.",
    "",
    `1. Choose your password with this link (it works once): ${added.link}`,
    `2. Then sign in at ${signIn} with this e-mail address.`,
    "",
    "Please do not share the link or your password.",
  ].join("\n");
  const mail = `mailto:${encodeURIComponent(added.email)}?subject=${encodeURIComponent(
    "Your Baalshravya dashboard access",
  )}&body=${encodeURIComponent(body)}`;
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(added.link);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopied(false);
    }
  };
  return (
    <Notice tone="pass" icon={CheckCircle2}>
      <p className="font-semibold">
        {added.name} ({added.email}) now has read-only access.
      </p>
      <p className="mt-1">
        {added.created
          ? "Send them this link to choose their password. It works once;"
          : "They can sign in with their existing password, or choose a new one with this link. It works once;"}{" "}
        later they can use “Forgot password?” on the sign-in page.
      </p>
      <input
        readOnly
        value={added.link}
        aria-label="Link to choose a password"
        onFocus={(e) => e.target.select()}
        className={`${inputClass} mt-2 bg-white font-mono text-xs`}
      />
      <div className="mt-2 flex flex-wrap items-center gap-3">
        <Button icon={Copy} className="h-8 px-3 text-xs" onClick={copy}>
          {copied ? "Copied" : "Copy link"}
        </Button>
        <a href={mail} className="inline-flex items-center gap-1.5 text-sm font-semibold underline">
          <Mail className="h-4 w-4" aria-hidden /> Write an e-mail with the link
        </a>
        <button type="button" className="text-sm font-semibold underline" onClick={onDismiss}>
          Dismiss
        </button>
      </div>
    </Notice>
  );
}

function RemoveDialog({ viewer, onClose, onRemoved }: { viewer: DashboardUser; onClose: () => void; onRemoved: () => void }) {
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const remove = async () => {
    setBusy(true);
    setErr(null);
    try {
      await sendJson(`/api/staff?uid=${encodeURIComponent(viewer.uid)}`, "DELETE");
      onRemoved();
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Could not remove access");
      setBusy(false);
    }
  };
  return (
    <Modal
      title="Remove access?"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="danger" icon={Trash2} loading={busy} onClick={remove}>
            Remove access
          </Button>
        </>
      }
    >
      <p className="text-sm text-slate-700">
        <span className="font-semibold">{viewer.name || viewer.email}</span> ({viewer.email}) is signed out at once and can no
        longer open the dashboard. You can give access again later.
      </p>
      {err && (
        <div className="mt-3">
          <ErrorNotice message={err} />
        </div>
      )}
    </Modal>
  );
}
