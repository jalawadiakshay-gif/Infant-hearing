export const dynamic = "force-dynamic";

import { db } from "@/lib/firebase-admin";
import { requireAdmin } from "@/lib/require-admin";
import { iso, serverError } from "@/lib/server/records";
import type { AuditEntry } from "@/lib/types";

/** The latest 300 entries of the Activity log, newest first. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const snap = await db.collection("auditLog").orderBy("at", "desc").limit(300).get();
    const entries: AuditEntry[] = snap.docs.map((doc) => {
      const d = doc.data();
      return {
        id: doc.id,
        at: iso(d.at),
        actorEmail: typeof d.actorEmail === "string" ? d.actorEmail : null,
        action: d.action,
        targetLabel: typeof d.targetLabel === "string" ? d.targetLabel : null,
        details: d.details && typeof d.details === "object" ? d.details : null,
      };
    });
    return Response.json({ entries });
  } catch (err) {
    return serverError("api/audit", err);
  }
}
