export const dynamic = "force-dynamic";

import { NextResponse } from "next/server";
import { db, getAdminAuth } from "@/lib/firebase-admin";
import { requireAdmin } from "@/lib/require-admin";
import { FieldValue } from "firebase-admin/firestore";
import { loadRecords, serverError } from "@/lib/server/records";
import { deletionBlockers } from "@/lib/asha-delete";
import type { AshaPerformance } from "@/lib/types";

/**
 * ASHA workers sign in to the mobile app with their ASHA ID and a 6-digit
 * PIN. Internally the ID maps to this Firebase e-mail/password account —
 * keep in sync with AshaProvider.emailForAshaId() in the Flutter app.
 */
function emailForAshaId(ashaId: string): string {
  return `${ashaId.trim().toLowerCase()}@asha.baalshravya.app`;
}

const ASHA_ID_RE = /^[A-Za-z0-9_-]{3,32}$/;
const PIN_RE = /^\d{6}$/;
const PHONE_RE = /^[6-9]\d{9}$/;

/** ASHA workers with their programme figures (best coverage first). */
export async function GET(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;
  try {
    const { ashas, children, screenings, referrals, followups } = await loadRecords();
    const workers: AshaPerformance[] = ashas.map((a) => {
      const mine = children.filter((c) => c.createdBy === a.uid);
      const myScreenings = screenings.filter((s) => s.conductedBy === a.uid);
      const myReferrals = referrals.filter((r) => r.ashaId === a.uid);
      const myFollowups = followups.filter((f) => f.ashaId === a.uid);
      return {
        ...a,
        childrenRegistered: mine.length,
        childrenScreened: mine.filter((c) => c.lastScreening).length,
        screeningsDone: myScreenings.length,
        referralsMade: myReferrals.length,
        pendingReferrals: myReferrals.filter((r) => r.status === "pending").length,
        followupsDone: myFollowups.filter((f) => f.completed).length,
        overdueVisits: myFollowups.filter((f) => f.isOverdue).length,
        lastActivity: myScreenings[0]?.date ?? null,
      };
    });
    workers.sort((x, y) => y.screeningsDone - x.screeningsDone || x.name.localeCompare(y.name));
    return Response.json({ workers, total: workers.length });
  } catch (err) {
    return serverError("api/asha", err);
  }
}

/** Creates an ASHA worker account (Firebase Auth + users/{uid} profile). */
export async function POST(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const name = String(body.name ?? "").trim();
  const phone = String(body.phone ?? "").trim();
  const ashaId = String(body.ashaId ?? "").trim().toUpperCase();
  const pin = String(body.pin ?? "").trim();
  const district = String(body.district ?? "").trim();
  const village = String(body.village ?? "").trim();
  const phc = String(body.phc ?? "").trim();

  if (!name) return NextResponse.json({ error: "Name is required" }, { status: 400 });
  if (!PHONE_RE.test(phone)) return NextResponse.json({ error: "Enter a valid 10-digit mobile number" }, { status: 400 });
  if (!ASHA_ID_RE.test(ashaId)) {
    return NextResponse.json({ error: "ASHA ID must be 3-32 letters, digits, - or _" }, { status: 400 });
  }
  if (!PIN_RE.test(pin)) return NextResponse.json({ error: "PIN must be exactly 6 digits" }, { status: 400 });

  try {
    const user = await getAdminAuth().createUser({
      email: emailForAshaId(ashaId),
      password: pin,
      displayName: name,
    });
    await db.collection("users").doc(user.uid).set({
      name,
      phone,
      role: "asha",
      ashaId,
      district: district || null,
      village: village || null,
      phc: phc || null,
      lang: "en",
      createdAt: FieldValue.serverTimestamp(),
    });
    return NextResponse.json({ uid: user.uid, ashaId }, { status: 201 });
  } catch (err) {
    const code = (err as { code?: string }).code ?? "";
    if (code === "auth/email-already-exists") {
      return NextResponse.json({ error: `ASHA ID ${ashaId} already has an account` }, { status: 409 });
    }
    return serverError("api/asha POST", err);
  }
}

/**
 * Updates an ASHA worker: reset the PIN, enable / disable the account, or
 * correct profile details (name, phone, health centre, village, district).
 */
export async function PATCH(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return NextResponse.json({ error: "Invalid JSON body" }, { status: 400 });
  }
  const uid = String(body.uid ?? "");
  if (!uid) return NextResponse.json({ error: "uid is required" }, { status: 400 });

  try {
    const profile = await db.collection("users").doc(uid).get();
    if (!profile.exists || profile.data()?.role !== "asha") {
      return NextResponse.json({ error: "Not an ASHA worker account" }, { status: 404 });
    }

    const authUpdate: { password?: string; disabled?: boolean; displayName?: string } = {};
    const profileUpdate: Record<string, unknown> = {};

    if (body.pin !== undefined) {
      const pin = String(body.pin).trim();
      if (!PIN_RE.test(pin)) return NextResponse.json({ error: "PIN must be exactly 6 digits" }, { status: 400 });
      authUpdate.password = pin;
    }
    if (typeof body.disabled === "boolean") {
      authUpdate.disabled = body.disabled;
      profileUpdate.disabled = body.disabled;
    }
    if (typeof body.name === "string") {
      const name = body.name.trim();
      if (!name) return NextResponse.json({ error: "Name is required" }, { status: 400 });
      profileUpdate.name = name;
      authUpdate.displayName = name;
    }
    if (typeof body.phone === "string") {
      const phone = body.phone.trim();
      if (!PHONE_RE.test(phone)) return NextResponse.json({ error: "Enter a valid 10-digit mobile number" }, { status: 400 });
      profileUpdate.phone = phone;
    }
    for (const field of ["phc", "village", "district"] as const) {
      if (typeof body[field] === "string") {
        const v = (body[field] as string).trim();
        profileUpdate[field] = v || null;
      }
    }

    if (Object.keys(authUpdate).length === 0 && Object.keys(profileUpdate).length === 0) {
      return NextResponse.json({ error: "Nothing to update" }, { status: 400 });
    }
    if (Object.keys(authUpdate).length > 0) await getAdminAuth().updateUser(uid, authUpdate);
    if (Object.keys(profileUpdate).length > 0) {
      await db.collection("users").doc(uid).set(profileUpdate, { merge: true });
    }
    return NextResponse.json({ ok: true });
  } catch (err) {
    return serverError("api/asha PATCH", err);
  }
}

/**
 * Deletes an ASHA worker's account (sign-in + profile), for mistakes and test
 * accounts. Refused while the worker has any babies, screenings, referrals or
 * home visits: such a worker is disabled instead, so no baby is left without
 * an ASHA worker. `DELETE /api/asha?uid=…`
 */
export async function DELETE(req: Request) {
  const auth = await requireAdmin(req);
  if ("error" in auth) return auth.error;

  const uid = (new URL(req.url).searchParams.get("uid") ?? "").trim();
  if (!uid) return NextResponse.json({ error: "uid is required" }, { status: 400 });

  try {
    const ref = db.collection("users").doc(uid);
    const profile = await ref.get();
    if (!profile.exists || profile.data()?.role !== "asha") {
      return NextResponse.json({ error: "Not an ASHA worker account" }, { status: 404 });
    }

    const count = async (collection: string, field: string) =>
      (await db.collection(collection).where(field, "==", uid).count().get()).data().count;
    const [babies, screenings, referrals, visits] = await Promise.all([
      count("children", "createdBy"),
      count("screenings", "conductedBy"),
      count("referrals", "ashaId"),
      count("followups", "ashaId"),
    ]);
    const blockers = deletionBlockers({ babies, screenings, referrals, visits });
    if (blockers.length > 0) {
      return NextResponse.json(
        { error: `This worker has ${blockers.join(", ")}, so the account cannot be deleted. Disable it instead.`, blockers },
        { status: 409 },
      );
    }

    // Sign-in first (also removes a linked Google login), then the profile —
    // a retry after a half-finished delete still completes.
    try {
      await getAdminAuth().deleteUser(uid);
    } catch (err) {
      if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
    }
    await ref.delete();
    return NextResponse.json({ ok: true });
  } catch (err) {
    return serverError("api/asha DELETE", err);
  }
}
