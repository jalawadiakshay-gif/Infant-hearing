export const dynamic = "force-dynamic";

import { FieldValue } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";
import { requireAdmin, requireStaff } from "@/lib/require-admin";
import { scopeRecords } from "@/lib/server/scope";
import { loadRecords, serverError } from "@/lib/server/records";

const STATUSES = ["pending", "scheduled", "visited", "tested", "resolved"];
const OUTCOMES = ["normal", "hearing_loss", "repeat"];

/** All referrals with child and ASHA names, newest first. */
export async function GET(req: Request) {
  const auth = await requireStaff(req);
  if ("error" in auth) return auth.error;
  try {
    const { referrals } = scopeRecords(await loadRecords(), auth);
    return Response.json({ referrals, total: referrals.length });
  } catch (err) {
    return serverError("api/referrals", err);
  }
}

/**
 * Updates a referral. Only the fields sent are changed — the ASHA worker's
 * notes are never wiped by a status change (they were before).
 */
export async function PATCH(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return Response.json({ error: "Invalid request" }, { status: 400 });
  }
  const referralId = typeof body.referralId === "string" ? body.referralId : "";
  if (!referralId) return Response.json({ error: "referralId is required" }, { status: 400 });

  const update: Record<string, unknown> = {};
  if (body.status !== undefined) {
    if (typeof body.status !== "string" || !STATUSES.includes(body.status)) {
      return Response.json({ error: "Unknown status" }, { status: 400 });
    }
    update.status = body.status;
  }
  if (body.outcome !== undefined) {
    if (body.outcome === null || body.outcome === "") update.outcome = FieldValue.delete();
    else if (typeof body.outcome === "string" && OUTCOMES.includes(body.outcome)) update.outcome = body.outcome;
    else return Response.json({ error: "Unknown diagnostic result" }, { status: 400 });
  }
  if (typeof body.hospital === "string") update.hospital = body.hospital.trim().slice(0, 200);
  if (typeof body.notes === "string") update.notes = body.notes.trim().slice(0, 2000);
  if (Object.keys(update).length === 0) return Response.json({ error: "Nothing to update" }, { status: 400 });

  try {
    const ref = db.collection("referrals").doc(referralId);
    const snap = await ref.get();
    if (!snap.exists) return Response.json({ error: "Referral not found" }, { status: 404 });
    await ref.update({
      ...update,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: auth.user.email ?? auth.user.uid,
    });
    return Response.json({ ok: true });
  } catch (err) {
    return serverError("api/referrals PATCH", err);
  }
}
