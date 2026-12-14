export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";
import { requireAdmin } from "@/lib/require-admin";
import { iso, serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";
import { parseRemindBody } from "@/lib/visit-reminders";
import type { LastReminder } from "@/lib/types";

// The last overdue-visit reminder per worker, in Firestore
// `visitReminders/{ashaUid}` (only the time, the admin and the number of
// visits). Dashboard only: the security rules give the app no access.
const reminders = () => db.collection("visitReminders");

/** When each worker was last reminded. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const snap = await reminders().get();
    const last: Record<string, LastReminder> = {};
    for (const doc of snap.docs) {
      const d = doc.data();
      last[doc.id] = {
        at: iso(d.at),
        by: typeof d.by === "string" ? d.by : null,
        visits: typeof d.visits === "number" ? d.visits : 0,
      };
    }
    return Response.json({ last });
  } catch (err) {
    return serverError("api/followups/remind GET", err);
  }
}

/**
 * Records that an admin opened a WhatsApp reminder for a worker. The message
 * itself goes from the admin's own WhatsApp. Body: { ashaUid, visits, language }.
 */
export async function POST(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const parsed = parseRemindBody(body);
  if ("error" in parsed) return NextResponse.json({ error: parsed.error }, { status: 400 });

  try {
    const profile = await db.collection("users").doc(parsed.ashaUid).get();
    const p = profile.data();
    if (!profile.exists || p?.role !== "asha") {
      return NextResponse.json({ error: "Not an ASHA worker account" }, { status: 404 });
    }
    await reminders().doc(parsed.ashaUid).set({
      at: FieldValue.serverTimestamp(),
      by: auth.user.email ?? auth.user.uid,
      visits: parsed.visits,
      language: parsed.language,
    });
    await recordAudit(
      auth.user,
      "asha.remind",
      { uid: parsed.ashaUid, label: `${p.ashaId ?? "ASHA"} · ${p.name ?? ""}` },
      { visits: parsed.visits, language: parsed.language },
    );
    return NextResponse.json({ ok: true });
  } catch (err) {
    return serverError("api/followups/remind POST", err);
  }
}
