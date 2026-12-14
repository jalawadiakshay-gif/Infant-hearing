export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import type { DocumentData, Query } from "firebase-admin/firestore";
import { db, getAdminAuth, getBucket } from "@/lib/firebase-admin";
import { isAdminEmail, requireAdmin } from "@/lib/require-admin";
import { loadRecords, serverError } from "@/lib/server/records";
import { recordAudit } from "@/lib/server/audit";
import { markAccountDeleted } from "@/lib/server/deleted-accounts";
import {
  CONFIRM_WORD,
  chunks,
  isDeletableRole,
  isDeletionReason,
  planAccountDeletion,
  type DeletionInput,
} from "@/lib/account-delete";
import type { ParentAccountRow } from "@/lib/types";

const UID_RE = /^[A-Za-z0-9_-]{1,128}$/;
// ASHA ID sign-ins (see emailForAshaId in app/api/asha/route.ts).
const ASHA_EMAIL_DOMAIN = "@asha.baalshravya.app";
const str = (v: unknown): string | null => (typeof v === "string" && v !== "" ? v : null);

/** Parent accounts for the Account deletion page; those that asked come first. */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const { users, children, screenings } = await loadRecords();
    const parents: ParentAccountRow[] = [...users.values()]
      .filter((u) => isDeletableRole(u.role))
      .map((u) => ({
        uid: u.uid,
        name: u.name,
        phone: u.phone,
        email: u.email ?? null,
        createdAt: u.createdAt ?? null,
        deletionRequestedAt: u.deletionRequestedAt ?? null,
        babies: children.filter((c) => c.createdBy === u.uid).length,
        screenings: screenings.filter((s) => s.conductedBy === u.uid).length,
      }));
    parents.sort((a, b) => {
      if (a.deletionRequestedAt && b.deletionRequestedAt) return a.deletionRequestedAt.localeCompare(b.deletionRequestedAt);
      if (a.deletionRequestedAt || b.deletionRequestedAt) return a.deletionRequestedAt ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
    return Response.json({ parents, requests: parents.filter((p) => p.deletionRequestedAt).length });
  } catch (err) {
    return serverError("api/account-deletion GET", err);
  }
}

/**
 * Deletes a parent's account and everything it holds: the babies it
 * registered with their screenings, home visits, referrals, report PDFs and
 * videos, then the sign-in and the profile. Cannot be undone.
 * Body: { uid, reason, confirm: "DELETE" }.
 *
 * Retry-safe: the sign-in goes first (no new data can arrive), the profile
 * last, so after a failure the account is still listed and "Delete" finishes
 * the job.
 */
export async function POST(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const uid = String(body.uid ?? "").trim();
  if (!UID_RE.test(uid)) return NextResponse.json({ error: "uid is required" }, { status: 400 });
  if (body.confirm !== CONFIRM_WORD) {
    return NextResponse.json({ error: `Type ${CONFIRM_WORD} to confirm` }, { status: 400 });
  }
  if (!isDeletionReason(body.reason)) {
    return NextResponse.json({ error: "Choose why the account is being deleted" }, { status: 400 });
  }
  if (uid === auth.user.uid) {
    return NextResponse.json({ error: "You cannot delete your own account here" }, { status: 400 });
  }

  try {
    const userRef = db.collection("users").doc(uid);
    const profile = await userRef.get();
    if (profile.exists && !isDeletableRole(profile.data()?.role)) {
      return NextResponse.json(
        { error: "Only parent accounts can be deleted here. ASHA worker accounts are managed on the ASHA workers page." },
        { status: 409 },
      );
    }
    const adminAuth = getAdminAuth();
    let signInExists = true;
    try {
      const account = await adminAuth.getUser(uid);
      if (account.customClaims?.admin === true || isAdminEmail(account.email)) {
        return NextResponse.json({ error: "This is an administrator account" }, { status: 409 });
      }
      if (account.email?.toLowerCase().endsWith(ASHA_EMAIL_DOMAIN)) {
        return NextResponse.json(
          { error: "This is an ASHA worker sign-in. ASHA worker accounts are managed on the ASHA workers page." },
          { status: 409 },
        );
      }
    } catch (err) {
      if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
      signInExists = false;
    }
    if (!profile.exists && !signInExists) {
      return NextResponse.json({ error: "Account not found — it may already be deleted" }, { status: 404 });
    }

    // 1. Sign-in (and any linked Google login): nothing new can be saved.
    //    The deletion record tells the parent's phone to remove its copy.
    if (signInExists) {
      try {
        await adminAuth.deleteUser(uid);
      } catch (err) {
        if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
      }
    }
    await markAccountDeleted(uid);

    // 2. Everything the account holds.
    const plan = planAccountDeletion(uid, await loadOwnedRecords(uid));
    const bucket = getBucket();
    for (const id of plan.screeningIds) {
      await bucket.deleteFiles({ prefix: `screenings/${id}/` }); // report.pdf, video.mp4
    }
    await deleteDocs("screenings", plan.screeningIds);
    await deleteDocs("followups", plan.followupIds);
    await deleteDocs("referrals", plan.referralIds);
    await deleteDocs("children", plan.childIds);

    // 3. The profile last (it keeps the account listed until all is gone).
    await userRef.delete();

    const deleted = {
      babies: plan.childIds.length,
      screenings: plan.screeningIds.length,
      visits: plan.followupIds.length,
      referrals: plan.referralIds.length,
    };
    // No name or phone number in the log: the person asked to be forgotten.
    await recordAudit(auth.user, "account.delete", { uid, label: "Parent account" }, { reason: body.reason, ...deleted });
    return NextResponse.json({ ok: true, deleted });
  } catch (err) {
    return serverError("api/account-deletion POST", err);
  }
}

/** The account's babies, and the screenings, visits and referrals of those babies or made by it. */
async function loadOwnedRecords(uid: string): Promise<DeletionInput> {
  const children = await docs(db.collection("children").where("createdBy", "==", uid));
  const childIds = children.map((d) => d.id);
  const ofChildren = async (collection: string) =>
    (await Promise.all(chunks(childIds).map((ids) => docs(db.collection(collection).where("childId", "in", ids))))).flat();

  const [screeningsByChild, screeningsByUser, followupsByChild, followupsByUser, referralsByChild, referralsByUser] =
    await Promise.all([
      ofChildren("screenings"),
      docs(db.collection("screenings").where("conductedBy", "==", uid)),
      ofChildren("followups"),
      docs(db.collection("followups").where("ashaId", "==", uid)),
      ofChildren("referrals"),
      docs(db.collection("referrals").where("ashaId", "==", uid)),
    ]);

  return {
    children: children.map((d) => ({ id: d.id, createdBy: str(d.data.createdBy) })),
    screenings: [...screeningsByChild, ...screeningsByUser].map((d) => ({
      id: d.id,
      childId: str(d.data.childId),
      conductedBy: str(d.data.conductedBy),
    })),
    followups: [...followupsByChild, ...followupsByUser].map((d) => ({
      id: d.id,
      childId: str(d.data.childId),
      ashaId: str(d.data.ashaId),
    })),
    referrals: [...referralsByChild, ...referralsByUser].map((d) => ({
      id: d.id,
      childId: str(d.data.childId),
      ashaId: str(d.data.ashaId),
    })),
  };
}

async function docs(query: Query): Promise<{ id: string; data: DocumentData }[]> {
  return (await query.get()).docs.map((d) => ({ id: d.id, data: d.data() }));
}

async function deleteDocs(collection: string, ids: string[]): Promise<void> {
  for (const part of chunks(ids, 400)) {
    const batch = db.batch();
    for (const id of part) batch.delete(db.collection(collection).doc(id));
    await batch.commit();
  }
}
