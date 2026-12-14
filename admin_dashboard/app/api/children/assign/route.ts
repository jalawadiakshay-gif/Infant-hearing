export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import { FieldValue, type QueryDocumentSnapshot } from "firebase-admin/firestore";
import { db } from "@/lib/firebase-admin";
import { requireAdmin } from "@/lib/require-admin";
import { serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";
import { newOwnerOfOpenWork, parseAssignBody, previousCarer, type AssignItem } from "@/lib/asha-assign";
import type { AssignResult } from "@/lib/types";

type Worker = { uid: string; name: string; phone: string; ashaId: string | null };

const label = (w: Worker | null | undefined) => (w ? `${w.ashaId ?? "ASHA"} · ${w.name}` : "nobody");

/**
 * Assigns babies to ASHA workers, or removes the assignment.
 * Body: { items: [{ childId, ashaUid | null }] } (at most 200).
 *
 * The assigned worker then sees the baby in the app and can screen, visit
 * and refer it (firestore.rules). The baby's open visits and open referrals
 * that belonged to the worker who looked after it until now — the assigned
 * one, else the ASHA worker who registered it — move to the new one (or,
 * when the assignment is removed, to whoever registered the baby). The
 * worker's name and number are copied onto the baby so the family can call.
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
  const parsed = parseAssignBody(body);
  if ("error" in parsed) return NextResponse.json({ error: parsed.error }, { status: 400 });

  try {
    // The workers named in the request: active ASHA worker accounts only.
    const workers = new Map<string, Worker>();
    for (const uid of new Set(parsed.items.map((i) => i.ashaUid).filter((u): u is string => !!u))) {
      const snap = await db.collection("users").doc(uid).get();
      const d = snap.data();
      if (!snap.exists || d?.role !== "asha") {
        return NextResponse.json({ error: "One of the chosen people is not an ASHA worker" }, { status: 400 });
      }
      if (d.disabled === true) {
        return NextResponse.json({ error: `${d.name ?? "This ASHA worker"}'s account is disabled. Choose another worker.` }, { status: 409 });
      }
      workers.set(uid, {
        uid,
        name: typeof d.name === "string" && d.name.trim() ? d.name.trim() : "ASHA worker",
        phone: typeof d.phone === "string" ? d.phone.trim() : "",
        ashaId: typeof d.ashaId === "string" ? d.ashaId : null,
      });
    }

    const results: AssignResult[] = [];
    for (const item of parsed.items) {
      results.push(await assignOne(item, workers, auth.user));
    }

    const failed = results.filter((r) => r.status === "error");
    if (failed.length === results.length) {
      const notFound = failed.length === 1 && failed[0].error === NOT_FOUND;
      return NextResponse.json({ error: failed[0].error, results }, { status: notFound ? 404 : 409 });
    }
    return NextResponse.json({
      results,
      changed: results.filter((r) => r.status === "assigned" || r.status === "removed").length,
      failed: failed.length,
    });
  } catch (err) {
    return serverError("api/children/assign", err);
  }
}

const NOT_FOUND = "Baby not found — it may have been deleted";

async function assignOne(
  item: AssignItem,
  workers: Map<string, Worker>,
  actor: Parameters<typeof recordAudit>[0],
): Promise<AssignResult> {
  const childRef = db.collection("children").doc(item.childId);
  const target = item.ashaUid ? workers.get(item.ashaUid) ?? null : null;

  const outcome = await db.runTransaction(async (tx) => {
    const snap = await tx.get(childRef);
    if (!snap.exists) return { error: NOT_FOUND } as const;
    const d = snap.data() ?? {};
    const createdBy = typeof d.createdBy === "string" ? d.createdBy : "";
    const previous = typeof d.assignedAsha === "string" && d.assignedAsha ? (d.assignedAsha as string) : null;
    const code = typeof d.childCode === "string" ? d.childCode : null;

    if (target && target.uid === createdBy) {
      return { error: "This ASHA worker registered the baby and already looks after it" } as const;
    }
    if (previous === (target?.uid ?? null)) return { unchanged: true, code } as const;

    // Reads first (transaction rule), then writes.
    // The worker who looked after the baby until now: the assigned one, else
    // the ASHA worker who registered it (her open work moves with the baby,
    // so her reminders stop and the new worker's start).
    let creatorRole: string | null = null;
    if (!previous && createdBy) {
      const role = (await tx.get(db.collection("users").doc(createdBy))).data()?.role;
      creatorRole = typeof role === "string" ? role : null;
    }
    const carer = previousCarer(previous, createdBy, creatorRole);
    let visits: QueryDocumentSnapshot[] = [];
    let referrals: QueryDocumentSnapshot[] = [];
    if (carer) {
      const [fu, rf] = await Promise.all([
        tx.get(db.collection("followups").where("childId", "==", item.childId)),
        tx.get(db.collection("referrals").where("childId", "==", item.childId)),
      ]);
      visits = fu.docs.filter((f) => f.data().completed !== true && f.data().ashaId === carer);
      referrals = rf.docs.filter((r) => r.data().status !== "resolved" && r.data().ashaId === carer);
      const owner = newOwnerOfOpenWork(createdBy, target?.uid ?? null);
      for (const f of visits) tx.update(f.ref, { ashaId: owner });
      for (const r of referrals) tx.update(r.ref, { ashaId: owner });
    }

    tx.update(
      childRef,
      target
        ? {
            assignedAsha: target.uid,
            assignedAshaName: target.name,
            assignedAshaPhone: target.phone || FieldValue.delete(),
            assignedAt: FieldValue.serverTimestamp(),
          }
        : {
            assignedAsha: FieldValue.delete(),
            assignedAshaName: FieldValue.delete(),
            assignedAshaPhone: FieldValue.delete(),
            assignedAt: FieldValue.delete(),
          },
    );
    return { previous: carer, code, visitsMoved: visits.length, referralsMoved: referrals.length } as const;
  });

  if ("error" in outcome) return { childId: item.childId, status: "error", error: outcome.error };
  if ("unchanged" in outcome) return { childId: item.childId, status: "unchanged" };

  let from = "nobody";
  if (outcome.previous) {
    const known = workers.get(outcome.previous);
    const p = known ? null : (await db.collection("users").doc(outcome.previous).get()).data();
    from = known
      ? label(known)
      : p
        ? label({ uid: outcome.previous, name: String(p.name ?? "ASHA worker"), phone: "", ashaId: typeof p.ashaId === "string" ? p.ashaId : null })
        : "a removed account";
  }
  // The child code identifies the baby; no name or phone number in the log.
  await recordAudit(actor, "child.assignAsha", { uid: item.childId, label: outcome.code ? `Baby ${outcome.code}` : "Baby" }, {
    to: label(target),
    from,
    visitsMoved: outcome.visitsMoved,
    referralsMoved: outcome.referralsMoved,
  });
  return {
    childId: item.childId,
    status: target ? "assigned" : "removed",
    visitsMoved: outcome.visitsMoved,
    referralsMoved: outcome.referralsMoved,
  };
}
