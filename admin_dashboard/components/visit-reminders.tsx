"use client";

import Link from "next/link";
import { useMemo, useState } from "react";
import { MessageCircle } from "lucide-react";
import { Badge, Button, EmptyState, ErrorNotice, Modal, Notice, Select } from "@/components/ui";
import { plural } from "@/lib/labels";
import { whatsappLink } from "@/lib/share";
import { formatDate } from "@/lib/utils";
import { sendJson, useApi } from "@/lib/use-api";
import {
  REMINDER_LANGUAGES,
  isReminderLanguage,
  overdueByWorker,
  visitReminderMessage,
  type ReminderLanguage,
} from "@/lib/visit-reminders";
import type { AshaPerformance, FollowupRow, LastReminder } from "@/lib/types";

/**
 * Overdue home visits per ASHA worker, each with a WhatsApp reminder: the
 * admin's WhatsApp opens with the message written to the worker's number
 * and the admin presses Send.
 */
export function VisitRemindersDialog({ followups, onClose }: { followups: FollowupRow[]; onClose: () => void }) {
  const workers = useApi<{ workers: AshaPerformance[] }>("/api/asha");
  const history = useApi<{ last: Record<string, LastReminder> }>("/api/followups/remind");
  const [lang, setLang] = useState<ReminderLanguage>("en");
  const [opened, setOpened] = useState<Record<string, true>>({});
  const [showing, setShowing] = useState<string | null>(null);
  const [saveError, setSaveError] = useState<string | null>(null);

  const { reminders, withoutWorker } = useMemo(
    () =>
      overdueByWorker(
        followups,
        (workers.data?.workers ?? []).map((w) => ({ uid: w.uid, name: w.name, phone: w.phone, disabled: w.disabled })),
      ),
    [followups, workers.data],
  );

  // Keeps a note of the reminder (time, admin, number of visits) and an
  // Activity log entry. WhatsApp opens anyway, also if this fails.
  const record = async (uid: string, visits: number) => {
    setOpened((o) => ({ ...o, [uid]: true }));
    setSaveError(null);
    try {
      await sendJson("/api/followups/remind", "POST", { ashaUid: uid, visits, language: lang });
    } catch (e) {
      setSaveError(e instanceof Error ? e.message : "Could not note the reminder");
    }
  };

  return (
    <Modal title="Remind ASHA workers about overdue visits" onClose={onClose} wide footer={<Button onClick={onClose}>Close</Button>}>
      <div className="space-y-4 text-sm">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
          <p className="max-w-xl text-slate-600">
            WhatsApp opens with the message written to the worker; you press Send. Babies are listed only by their ID and
            village — the worker finds the details under Follow-ups in the app.
          </p>
          <label className="flex shrink-0 flex-col gap-1 text-xs font-semibold text-slate-600">
            Message language
            <Select
              value={lang}
              onChange={(v) => isReminderLanguage(v) && setLang(v)}
              options={REMINDER_LANGUAGES}
              label="Message language"
            />
          </label>
        </div>

        {workers.error && <ErrorNotice message={workers.error} onRetry={workers.reload} />}
        {saveError && <ErrorNotice message={`WhatsApp opened, but the reminder could not be noted: ${saveError}`} />}
        {withoutWorker > 0 && (
          <Notice tone="monitor">
            {plural(withoutWorker, "overdue visit is", "overdue visits are")} for babies without an ASHA worker.{" "}
            <Link href="/children?asha=none" className="font-semibold underline">
              Assign workers to those babies
            </Link>{" "}
            first.
          </Notice>
        )}

        {workers.loading && !workers.data ? (
          <div className="space-y-2" aria-busy="true">
            {[0, 1, 2].map((i) => (
              <div key={i} className="h-16 animate-pulse rounded-lg bg-slate-100" />
            ))}
          </div>
        ) : workers.data && reminders.length === 0 ? (
          <EmptyState icon={MessageCircle} title="No reminders to send" message="No ASHA worker has an overdue visit." />
        ) : (
          <ul className="divide-y divide-line rounded-lg border border-line">
            {reminders.map(({ worker, visits }) => {
              const message = visitReminderMessage(worker.name, visits, lang);
              const link = worker.disabled ? null : whatsappLink(worker.phone, message);
              const last = history.data?.last[worker.uid];
              return (
                <li key={worker.uid} className="px-4 py-3">
                  <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
                    <div className="min-w-0">
                      <p className="font-semibold text-ink">
                        {worker.name || "ASHA worker"}
                        {worker.disabled && (
                          <Badge tone="neutral" className="ml-2 align-middle">
                            Disabled
                          </Badge>
                        )}
                      </p>
                      <p className="text-slate-600">
                        <span className="font-semibold text-rose-700">{plural(visits.length, "overdue visit")}</span> · oldest{" "}
                        {plural(visits[0].daysOverdue, "day")} late
                      </p>
                      <p className="text-xs text-slate-500">
                        {opened[worker.uid]
                          ? "Reminder opened just now"
                          : last?.at
                            ? `Last reminded ${formatDate(last.at)}${last.by ? ` by ${last.by}` : ""}`
                            : "Not reminded yet"}
                      </p>
                    </div>
                    <div className="flex shrink-0 flex-wrap items-center gap-3">
                      <button
                        type="button"
                        className="text-sm font-semibold text-brand-700 underline"
                        aria-expanded={showing === worker.uid}
                        onClick={() => setShowing((s) => (s === worker.uid ? null : worker.uid))}
                      >
                        {showing === worker.uid ? "Hide message" : "Show message"}
                      </button>
                      {link ? (
                        <a
                          href={link}
                          target="_blank"
                          rel="noopener noreferrer"
                          onClick={() => void record(worker.uid, visits.length)}
                          className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-700 px-3 py-1.5 text-sm font-semibold text-white hover:bg-emerald-800 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-emerald-700"
                        >
                          <MessageCircle className="h-4 w-4" aria-hidden="true" />
                          Open WhatsApp
                        </a>
                      ) : (
                        <span className="max-w-[16rem] text-xs text-slate-500">
                          {worker.disabled
                            ? "The account is disabled: assign this worker's babies to someone else."
                            : "No valid mobile number — add it on the ASHA workers page."}
                        </span>
                      )}
                    </div>
                  </div>
                  {showing === worker.uid && (
                    <pre className="mt-3 whitespace-pre-wrap rounded-lg bg-slate-50 p-3 font-sans text-sm text-slate-700">
                      {message}
                    </pre>
                  )}
                </li>
              );
            })}
          </ul>
        )}
      </div>
    </Modal>
  );
}
