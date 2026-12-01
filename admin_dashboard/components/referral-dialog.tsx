"use client";

import { useState } from "react";
import { Button, ErrorNotice, Field, inputClass, Modal, Notice, Select } from "@/components/ui";
import { REFERRAL_OUTCOME_LABELS, REFERRAL_STATUS_LABELS } from "@/lib/analytics";
import { sendJson } from "@/lib/use-api";
import { cn, formatDate } from "@/lib/utils";
import type { ReferralRow } from "@/lib/types";

/** Update a referral: status, diagnostic result, hospital and notes. */
export default function ReferralDialog({ referral, onClose, onSaved }: { referral: ReferralRow; onClose: () => void; onSaved: () => void }) {
  const [status, setStatus] = useState<string>(referral.status);
  const [outcome, setOutcome] = useState<string>(referral.outcome ?? "");
  const [hospital, setHospital] = useState(referral.hospital);
  const [notes, setNotes] = useState(referral.notes ?? "");
  const [saving, setSaving] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const showOutcome = status === "tested" || status === "resolved";

  const save = async () => {
    setSaving(true);
    setErr(null);
    try {
      await sendJson("/api/referrals", "PATCH", {
        referralId: referral.referralId,
        status,
        outcome: showOutcome ? outcome || null : undefined,
        hospital,
        notes,
      });
      onSaved();
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Could not save");
      setSaving(false);
    }
  };

  return (
    <Modal
      title="Update hospital referral"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>Cancel</Button>
          <Button variant="primary" onClick={save} loading={saving}>
            Save changes
          </Button>
        </>
      }
    >
      <div className="space-y-4">
        <p className="text-sm text-slate-600">
          {referral.childName} · referred {formatDate(referral.date)}
          {referral.ashaName ? ` by ${referral.ashaName}` : ""}
        </p>
        <Field label="Step" hint="Where the baby is in the hospital process.">
          <Select
            label="Step"
            value={status}
            onChange={setStatus}
            className="w-full"
            options={Object.entries(REFERRAL_STATUS_LABELS).map(([value, label]) => ({ value, label }))}
          />
        </Field>
        {showOutcome && (
          <Field label="Hospital test result" hint="Result of the OAE / ABR hearing test at the hospital.">
            <Select
              label="Hospital test result"
              value={outcome}
              onChange={setOutcome}
              className="w-full"
              options={[{ value: "", label: "Not known yet" }, ...Object.entries(REFERRAL_OUTCOME_LABELS).map(([value, label]) => ({ value, label }))]}
            />
          </Field>
        )}
        {outcome === "hearing_loss" && showOutcome && (
          <Notice tone="refer">
            Make sure the family is linked to the DEIC / audiologist for hearing aids and therapy before 6 months of age. Set
            the step to “Closed” once the care plan has started.
          </Notice>
        )}
        <Field label="Hospital / audiology centre">
          <input className={inputClass} value={hospital} onChange={(e) => setHospital(e.target.value)} maxLength={200} />
        </Field>
        <Field label="Notes" hint="Notes are shared with the ASHA worker's record.">
          <textarea
            className={cn(inputClass, "h-24 py-2")}
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            maxLength={2000}
          />
        </Field>
        {err && <ErrorNotice message={err} />}
      </div>
    </Modal>
  );
}
