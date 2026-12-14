"use client";

import { useMemo, useState } from "react";
import { MapPin, UserCheck, UserMinus, Users } from "lucide-react";
import { Badge, Button, EmptyState, ErrorNotice, Modal, Notice, SearchInput } from "@/components/ui";
import { planVillageMatches, suggestAshas, type AshaChoice } from "@/lib/asha-assign";
import { plural } from "@/lib/labels";
import { sendJson, useApi } from "@/lib/use-api";
import { cn } from "@/lib/utils";
import type { AshaPerformance, AssignResult, ChildRow } from "@/lib/types";

const toChoice = (w: AshaPerformance): AshaChoice => ({
  uid: w.uid,
  name: w.name,
  ashaId: w.ashaId ?? null,
  village: w.village ?? null,
  district: w.district ?? null,
  disabled: Boolean(w.disabled),
});

function useAshaChoices() {
  const { data, error, loading, reload } = useApi<{ workers: AshaPerformance[] }>("/api/asha");
  const choices = useMemo(() => (data?.workers ?? []).map(toChoice), [data]);
  return { choices, error, loading: loading && !data, reload };
}

async function assign(items: { childId: string; ashaUid: string | null }[]) {
  return sendJson<{ results: AssignResult[]; changed: number; failed: number }>("/api/children/assign", "POST", { items });
}

const movedText = (r: AssignResult | undefined) => {
  const moved = (r?.visitsMoved ?? 0) + (r?.referralsMoved ?? 0);
  return moved > 0 ? ` ${plural(moved, "open visit or referral", "open visits and referrals")} moved with the baby.` : "";
};

/** Choose (or remove) the ASHA worker who looks after one baby. */
export function AssignAshaDialog({
  child,
  onClose,
  onSaved,
}: {
  child: ChildRow;
  onClose: () => void;
  onSaved: (message: string) => void;
}) {
  const { choices, error, loading, reload } = useAshaChoices();
  const current = child.assignedAsha?.uid ?? null;
  const [selected, setSelected] = useState<string | null>(current);
  const [search, setSearch] = useState("");
  const [confirmRemove, setConfirmRemove] = useState(false);
  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);

  const ranked = useMemo(() => {
    const q = search.trim().toLowerCase();
    return suggestAshas(child, choices).filter(
      ({ asha }) =>
        !q || [asha.name, asha.ashaId, asha.village, asha.district].some((v) => v && v.toLowerCase().includes(q)),
    );
  }, [child, choices, search]);
  const chosen = choices.find((a) => a.uid === selected) ?? null;

  const save = async (ashaUid: string | null) => {
    setSaving(true);
    setSaveError(null);
    try {
      const res = await assign([{ childId: child.childId, ashaUid }]);
      const r = res.results[0];
      if (r?.status === "error") throw new Error(r.error ?? "Could not save");
      onSaved(
        ashaUid
          ? `${child.name} is now looked after by ${chosen?.name ?? "the chosen ASHA worker"}.${movedText(r)}`
          : `${child.name} no longer has an assigned ASHA worker.${movedText(r)}`,
      );
    } catch (e) {
      setSaveError(e instanceof Error ? e.message : "Could not save");
      setSaving(false);
    }
  };

  return (
    <Modal
      title="ASHA worker for this baby"
      onClose={onClose}
      footer={
        confirmRemove ? (
          <>
            <Button onClick={() => setConfirmRemove(false)} disabled={saving}>
              Keep the worker
            </Button>
            <Button variant="danger" icon={UserMinus} loading={saving} onClick={() => save(null)}>
              Remove the worker
            </Button>
          </>
        ) : (
          <>
            {current && (
              <Button variant="ghost" icon={UserMinus} className="mr-auto text-rose-700" onClick={() => setConfirmRemove(true)} disabled={saving}>
                Remove the worker
              </Button>
            )}
            <Button onClick={onClose} disabled={saving}>
              Cancel
            </Button>
            <Button
              variant="primary"
              icon={UserCheck}
              loading={saving}
              disabled={!selected || selected === current}
              onClick={() => save(selected)}
            >
              Save
            </Button>
          </>
        )
      }
    >
      <div className="space-y-4">
        <p className="text-sm text-slate-700">
          The worker sees <strong>{child.name}</strong>{" "}
          in the Baalshravya app and can screen the baby, visit the family and make hospital referrals. The family sees
          the worker&apos;s name and phone number.
        </p>
        {confirmRemove ? (
          <Notice tone="monitor">
            {child.assignedAsha?.name ?? "The worker"}{" "}
            will no longer see this baby. The baby&apos;s open visits and referrals that belong to the worker go back
            to{" "}
            {child.registeredByRole === "asha" ? "the ASHA worker who registered the baby" : "the family"}.
          </Notice>
        ) : (
          <>
            {child.assignedAsha?.disabled && (
              <Notice tone="refer">
                {child.assignedAsha.name}&apos;s account is disabled, so nobody is visiting this baby. Choose another worker.
              </Notice>
            )}
            {error ? (
              <ErrorNotice message={error} onRetry={reload} />
            ) : loading ? (
              <div className="space-y-2" aria-busy>
                {Array.from({ length: 4 }).map((_, i) => (
                  <div key={i} className="h-14 animate-pulse rounded-lg bg-slate-100" />
                ))}
              </div>
            ) : ranked.length === 0 && !search ? (
              <EmptyState
                icon={Users}
                title="No active ASHA workers"
                message="Add the village's ASHA worker on the ASHA workers page first."
              />
            ) : (
              <>
                <SearchInput value={search} onChange={setSearch} placeholder="Search by name, ASHA ID or village" />
                <ul className="max-h-80 space-y-2 overflow-y-auto pr-1" role="radiogroup" aria-label="ASHA workers">
                  {ranked.map(({ asha, match }) => (
                    <li key={asha.uid}>
                      <label
                        className={cn(
                          "flex cursor-pointer items-start gap-3 rounded-lg border p-3 hover:bg-brand-50/40",
                          selected === asha.uid ? "border-brand-500 bg-brand-50/60" : "border-line",
                        )}
                      >
                        <input
                          type="radio"
                          name="asha"
                          className="mt-1 h-4 w-4 accent-brand-600"
                          checked={selected === asha.uid}
                          onChange={() => setSelected(asha.uid)}
                        />
                        <span className="min-w-0 flex-1">
                          <span className="flex flex-wrap items-center gap-2">
                            <span className="font-semibold text-ink">{asha.name}</span>
                            {asha.ashaId && <span className="font-mono text-xs text-slate-500">{asha.ashaId}</span>}
                            {asha.uid === current && <Badge tone="brand">Current</Badge>}
                            {match === "village" && <Badge tone="pass">Same village</Badge>}
                            {match === "district" && <Badge tone="neutral">Same district</Badge>}
                          </span>
                          <span className="mt-0.5 flex items-center gap-1 text-xs text-slate-500">
                            <MapPin className="h-3 w-3" aria-hidden />
                            {[asha.village, asha.district].filter(Boolean).join(", ") || "Village not recorded"}
                          </span>
                        </span>
                      </label>
                    </li>
                  ))}
                  {ranked.length === 0 && <li className="py-6 text-center text-sm text-slate-500">No ASHA worker matches.</li>}
                </ul>
              </>
            )}
          </>
        )}
        {saveError && <ErrorNotice message={saveError} />}
      </div>
    </Modal>
  );
}

/**
 * Assigns every family-registered baby without a worker to the ASHA worker of
 * its village — where exactly one active worker covers that village.
 */
export function VillageMatchDialog({
  babies,
  onClose,
  onSaved,
}: {
  babies: ChildRow[];
  onClose: () => void;
  onSaved: (message: string) => void;
}) {
  const { choices, error, loading, reload } = useAshaChoices();
  const plan = useMemo(() => planVillageMatches(babies, choices), [babies, choices]);
  const byId = useMemo(() => new Map(babies.map((c) => [c.childId, c])), [babies]);
  const ashaById = useMemo(() => new Map(choices.map((a) => [a.uid, a])), [choices]);
  const [skipped, setSkipped] = useState<Set<string>>(new Set());
  const [saving, setSaving] = useState(false);
  const [saveError, setSaveError] = useState<string | null>(null);

  const chosen = plan.matches.filter((m) => !skipped.has(m.childId));
  const toggle = (id: string) =>
    setSkipped((s) => {
      const next = new Set(s);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });

  const save = async () => {
    setSaving(true);
    setSaveError(null);
    try {
      const res = await assign(chosen);
      const failed = res.results.filter((r) => r.status === "error");
      onSaved(
        `${plural(res.changed, "baby", "babies")} assigned to their village ASHA worker.` +
          (failed.length ? ` ${plural(failed.length, "baby", "babies")} could not be assigned: ${failed[0].error}` : ""),
      );
    } catch (e) {
      setSaveError(e instanceof Error ? e.message : "Could not save");
      setSaving(false);
    }
  };

  return (
    <Modal
      title="Assign babies by village"
      wide
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose} disabled={saving}>
            Cancel
          </Button>
          <Button variant="primary" icon={UserCheck} loading={saving} disabled={chosen.length === 0} onClick={save}>
            {chosen.length === 0 ? "Assign" : `Assign ${plural(chosen.length, "baby", "babies")}`}
          </Button>
        </>
      }
    >
      <div className="space-y-4">
        <p className="text-sm text-slate-700">
          Babies registered by their families are matched to the ASHA worker recorded for the same village. Untick a
          baby to leave it out. Each worker then sees the baby in the app; the family sees the worker&apos;s name and
          phone number.
        </p>
        {error ? (
          <ErrorNotice message={error} onRetry={reload} />
        ) : loading ? (
          <div className="space-y-2" aria-busy>
            {Array.from({ length: 4 }).map((_, i) => (
              <div key={i} className="h-10 animate-pulse rounded-lg bg-slate-100" />
            ))}
          </div>
        ) : (
          <>
            {plan.matches.length === 0 ? (
              <Notice tone="monitor">
                No baby could be matched: none of their villages has exactly one active ASHA worker. Check the workers&apos;
                villages on the ASHA workers page, or choose a worker on each baby&apos;s page.
              </Notice>
            ) : (
              <div className="overflow-x-auto rounded-lg border border-line">
                <table className="w-full text-left text-sm">
                  <thead className="bg-slate-50 text-xs uppercase tracking-wide text-slate-500">
                    <tr>
                      <th className="w-10 px-3 py-2">
                        <span className="sr-only">Include</span>
                      </th>
                      <th className="px-3 py-2">Baby</th>
                      <th className="px-3 py-2">Village</th>
                      <th className="px-3 py-2">ASHA worker</th>
                    </tr>
                  </thead>
                  <tbody>
                    {plan.matches.map((m) => {
                      const c = byId.get(m.childId);
                      const a = ashaById.get(m.ashaUid);
                      return (
                        <tr key={m.childId} className="border-t border-line">
                          <td className="px-3 py-2">
                            <input
                              type="checkbox"
                              className="h-4 w-4 accent-brand-600"
                              checked={!skipped.has(m.childId)}
                              onChange={() => toggle(m.childId)}
                              aria-label={`Assign ${c?.name ?? "this baby"}`}
                            />
                          </td>
                          <td className="px-3 py-2">
                            <p className="font-medium text-ink">{c?.name}</p>
                            <p className="font-mono text-xs text-slate-500">{c?.childCode ?? "No child ID"}</p>
                          </td>
                          <td className="px-3 py-2 text-slate-700">{c?.village}</td>
                          <td className="px-3 py-2 text-slate-700">
                            {a?.name}
                            {a?.ashaId && <span className="ml-1 font-mono text-xs text-slate-500">{a.ashaId}</span>}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            )}
            {(plan.noWorker.length > 0 || plan.several.length > 0) && (
              <ul className="list-disc space-y-1 pl-5 text-sm text-slate-600">
                {plan.noWorker.length > 0 && (
                  <li>
                    {plural(plan.noWorker.length, "baby has", "babies have")} no village recorded, or no active ASHA worker
                    in their village.
                  </li>
                )}
                {plan.several.length > 0 && (
                  <li>
                    {plural(plan.several.length, "baby lives", "babies live")}{" "}
                    in a village with several ASHA workers — choose the worker on the baby&apos;s page.
                  </li>
                )}
              </ul>
            )}
          </>
        )}
        {saveError && <ErrorNotice message={saveError} />}
      </div>
    </Modal>
  );
}
