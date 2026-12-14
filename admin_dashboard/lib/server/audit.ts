// Activity log: who did what in the dashboard, kept in Firestore `auditLog`
// (written and read only through the Admin SDK — the security rules give the
// app no access). Shown on the Activity log page.
import { FieldValue } from "firebase-admin/firestore";
import type { DecodedIdToken } from "firebase-admin/auth";
import { db } from "@/lib/firebase-admin";
import type { AuditAction } from "@/lib/types";

/**
 * Records an action that has already happened. Never throws: if the log
 * cannot be written, the action is not undone — the error goes to the server
 * log instead. Never pass PINs, passwords or health details in `details`.
 */
export async function recordAudit(
  actor: DecodedIdToken,
  action: AuditAction,
  target: { uid?: string | null; label?: string | null },
  details?: Record<string, string | number | boolean | null>,
): Promise<void> {
  try {
    await db.collection("auditLog").add({
      at: FieldValue.serverTimestamp(),
      actorUid: actor.uid,
      actorEmail: actor.email ?? null,
      action,
      targetUid: target.uid ?? null,
      targetLabel: target.label ?? null,
      details: details ?? null,
    });
  } catch (err) {
    console.error(`[audit] could not record ${action}`, err);
  }
}
